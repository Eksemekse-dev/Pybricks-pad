import { PadControl, isSliderKind } from '../types/pad';

export interface ProtocolRecord {
  name: string;
  isSlider: boolean;
  value: number;
}

export const PadProtocol = {
  maxNameBytes: 16,
  maxControls: 24,
  stopProgram: new Uint8Array([0x00]),
  startProgram: new Uint8Array([0x01]),
  /** Write app data command followed by the PhonePad marker (offset 0x5050). */
  header: [0x07, 0x50, 0x50] as const,

  serviceUUID: 'c5f50001-8280-46da-89f4-6d8051e4aeef',
  commandUUID: 'c5f50002-8280-46da-89f4-6d8051e4aeef',
  capabilitiesUUID: 'c5f50003-8280-46da-89f4-6d8051e4aeef',

  clipName(name: string): string {
    const encoder = new TextEncoder();
    let result = name;
    while (encoder.encode(result).length > this.maxNameBytes) {
      result = result.slice(0, -1);
    }
    return result;
  },

  encode(record: ProtocolRecord): Uint8Array {
    const encoder = new TextEncoder();
    const nameBytes = encoder.encode(this.clipName(record.name));
    const clamped = Math.max(-100, Math.min(100, Math.round(record.value)));
    const valueByte = clamped < 0 ? 256 + clamped : clamped;
    const first = (nameBytes.length & 0x7f) | (record.isSlider ? 0x80 : 0);
    const out = new Uint8Array(2 + nameBytes.length);
    out[0] = first;
    out[1] = valueByte;
    out.set(nameBytes, 2);
    return out;
  },

  takeMessage(queue: ProtocolRecord[], limit: number): { data: Uint8Array; remaining: ProtocolRecord[] } | null {
    const remaining = [...queue];
    const bytes: number[] = [...this.header];

    while (remaining.length > 0) {
      const record = remaining[0];
      if (!record.name) {
        remaining.shift();
        continue;
      }
      const encoded = this.encode(record);
      if (bytes.length + encoded.length > limit && bytes.length > this.header.length) {
        break;
      }
      for (let i = 0; i < encoded.length; i++) {
        bytes.push(encoded[i]);
      }
      remaining.shift();
    }

    if (bytes.length <= this.header.length) {
      return null;
    }

    return {
      data: new Uint8Array(bytes),
      remaining,
    };
  },

  enqueue(record: ProtocolRecord, queue: ProtocolRecord[]): ProtocolRecord[] {
    const next = [...queue];
    if (record.isSlider) {
      const idx = next.findIndex((r) => r.name === record.name);
      if (idx !== -1) {
        next[idx] = record;
        return next;
      }
    }
    next.push(record);
    return next;
  },

  programRunning(eventData: DataView): boolean | null {
    if (eventData.byteLength < 5 || eventData.getUint8(0) !== 0x00) {
      return null;
    }
    return (eventData.getUint8(1) & (1 << 6)) !== 0;
  },

  toHex(data: Uint8Array): string {
    return Array.from(data)
      .map((b) => b.toString(16).padStart(2, '0').toUpperCase())
      .join(' ');
  },

  toRecord(control: PadControl, value: number): ProtocolRecord {
    return {
      name: control.name,
      isSlider: isSliderKind(control.kind),
      value,
    };
  },
};
