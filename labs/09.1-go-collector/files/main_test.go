package main

import (
	"encoding/binary"
	"testing"
)

func TestDecodeEvent(t *testing.T) {
	raw := make([]byte, 20)
	binary.LittleEndian.PutUint32(raw, 42)
	copy(raw[4:], "true\x00ignored")
	event, err := decodeEvent(raw, 42)
	if err != nil || event.TGID != 42 || event.Comm != "true" {
		t.Fatalf("decoded event = %+v, error = %v", event, err)
	}
	if _, err := decodeEvent(raw[:19], 42); err == nil {
		t.Fatal("short event was accepted")
	}
	if _, err := decodeEvent(raw, 43); err == nil {
		t.Fatal("out-of-scope event was accepted")
	}
}

func TestBoundedQueueReportsOverflow(t *testing.T) {
	events := make(chan execEvent, 1)
	if !enqueue(events, execEvent{TGID: 1}) || enqueue(events, execEvent{TGID: 2}) {
		t.Fatal("bounded queue did not report overflow")
	}
}
