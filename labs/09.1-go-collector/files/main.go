package main

import (
	"bytes"
	"context"
	"encoding/binary"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"os/signal"
	"strconv"
	"syscall"
	"time"
	"unicode/utf8"

	"github.com/cilium/ebpf"
	"github.com/cilium/ebpf/link"
	"github.com/cilium/ebpf/ringbuf"
)

type execEvent struct {
	Type string `json:"type"`
	TGID uint32 `json:"tgid"`
	Comm string `json:"comm"`
}

type readResult struct {
	dropped uint64
	err     error
}

func decodeEvent(raw []byte, target uint32) (execEvent, error) {
	if len(raw) != 20 {
		return execEvent{}, fmt.Errorf("unexpected event size %d", len(raw))
	}
	tgid := binary.LittleEndian.Uint32(raw[:4])
	comm := raw[4:]
	if end := bytes.IndexByte(comm, 0); end >= 0 {
		comm = comm[:end]
	}
	if tgid != target || !utf8.Valid(comm) {
		return execEvent{}, errors.New("invalid or out-of-scope event")
	}
	return execEvent{Type: "exec", TGID: tgid, Comm: string(comm)}, nil
}

func enqueue(events chan<- execEvent, event execEvent) bool {
	select {
	case events <- event:
		return true
	default:
		return false
	}
}

func readEvents(ctx context.Context, reader *ringbuf.Reader, target uint32, events chan<- execEvent, done chan<- readResult) {
	var result readResult
	defer func() {
		close(events)
		done <- result
	}()
	for ctx.Err() == nil {
		reader.SetDeadline(time.Now().Add(250 * time.Millisecond))
		record, err := reader.Read()
		if errors.Is(err, os.ErrDeadlineExceeded) {
			continue
		}
		if err != nil {
			result.err = fmt.Errorf("read ring buffer: %w", err)
			return
		}
		event, err := decodeEvent(record.RawSample, target)
		if err != nil {
			result.err = err
			return
		}
		if !enqueue(events, event) {
			result.dropped++
		}
	}
}

func run(object string, target uint32, duration time.Duration, output io.Writer) (err error) {
	spec, err := ebpf.LoadCollectionSpec(object)
	if err != nil {
		return fmt.Errorf("open BPF object: %w", err)
	}
	objects, err := ebpf.NewCollection(spec)
	if err != nil {
		return fmt.Errorf("load BPF object: %w", err)
	}
	defer objects.Close()

	targetMap, eventsMap, program := objects.Maps["target"], objects.Maps["events"], objects.Programs["on_exec"]
	if targetMap == nil || eventsMap == nil || program == nil {
		return errors.New("object lacks the expected maps or program")
	}
	if err := targetMap.Put(uint32(0), target); err != nil {
		return fmt.Errorf("set target: %w", err)
	}
	reader, err := ringbuf.NewReader(eventsMap)
	if err != nil {
		return fmt.Errorf("open ring buffer: %w", err)
	}
	defer func() {
		if closeErr := reader.Close(); closeErr != nil {
			err = errors.Join(err, fmt.Errorf("close ring buffer: %w", closeErr))
		}
	}()
	trace, err := link.Tracepoint("sched", "sched_process_exec", program, nil)
	if err != nil {
		return fmt.Errorf("attach tracepoint: %w", err)
	}
	defer func() {
		if closeErr := trace.Close(); closeErr != nil {
			err = errors.Join(err, fmt.Errorf("detach tracepoint: %w", closeErr))
		}
	}()

	encoder := json.NewEncoder(output)
	if err := encoder.Encode(struct {
		Type   string `json:"type"`
		Target uint32 `json:"target"`
	}{"ready", target}); err != nil {
		return fmt.Errorf("write readiness: %w", err)
	}
	timed, cancel := context.WithTimeout(context.Background(), duration)
	defer cancel()
	ctx, stop := signal.NotifyContext(timed, os.Interrupt, syscall.SIGTERM)
	defer stop()
	events := make(chan execEvent, 32)
	done := make(chan readResult, 1)
	go readEvents(ctx, reader, target, events, done)

	var processed uint64
	var writeErr error
	for event := range events {
		if writeErr != nil {
			continue
		}
		if writeErr = encoder.Encode(event); writeErr != nil {
			cancel()
			continue
		}
		processed++
	}
	result := <-done
	if writeErr != nil {
		return fmt.Errorf("write event: %w", writeErr)
	}
	if result.err != nil {
		return result.err
	}
	if err := encoder.Encode(struct {
		Type        string `json:"type"`
		Processed   uint64 `json:"processed"`
		DroppedUser uint64 `json:"dropped_user"`
	}{"summary", processed, result.dropped}); err != nil {
		return fmt.Errorf("write summary: %w", err)
	}
	if processed == 0 || result.dropped != 0 {
		return fmt.Errorf("incomplete collection: processed=%d userspace_drops=%d", processed, result.dropped)
	}
	return nil
}

func main() {
	if len(os.Args) != 4 {
		fmt.Fprintf(os.Stderr, "Usage: %s program.bpf.o target-pid seconds\n", os.Args[0])
		os.Exit(2)
	}
	pid, pidErr := strconv.ParseUint(os.Args[2], 10, 32)
	seconds, timeErr := strconv.ParseUint(os.Args[3], 10, 16)
	if pidErr != nil || pid == 0 || timeErr != nil || seconds == 0 || seconds > 300 {
		fmt.Fprintln(os.Stderr, "Target PID must be positive and duration must be 1-300 seconds.")
		os.Exit(2)
	}
	if err := run(os.Args[1], uint32(pid), time.Duration(seconds)*time.Second, os.Stdout); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
