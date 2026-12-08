import { useState, useEffect, useRef, useCallback } from 'react';
import { PadControl, PybricksHub, isSliderKind } from '../types/pad';
import { PadProtocol, ProtocolRecord } from '../utils/padProtocol';

interface InternalHubConnection {
  hub: PybricksHub;
  device?: BluetoothDevice;
  commandChar?: BluetoothRemoteGATTCharacteristic;
  queue: ProtocolRecord[];
  inFlight: boolean;
}

export function useHubManager() {
  const [hubs, setHubs] = useState<PybricksHub[]>([
    {
      id: 'sim-technic-1',
      name: 'Technic Hub (Demo)',
      isSimulated: true,
      isReady: true,
      isProgramRunning: true,
      hubLimit: 185,
      lastPacketHex: '07 50 50',
      packetsSent: 0,
      hubType: 'Technic Hub',
    },
  ]);

  const [values, setValues] = useState<Record<string, { control: PadControl; value: number }>>({});
  const [bleSupported, setBleSupported] = useState<boolean>(false);
  const [bleError, setBleError] = useState<string | null>(null);

  const connectionsRef = useRef<Map<string, InternalHubConnection>>(new Map());
  const valuesRef = useRef(values);
  valuesRef.current = values;

  useEffect(() => {
    setBleSupported(typeof navigator !== 'undefined' && 'bluetooth' in navigator);

    // Register initial simulated hub in connections map
    connectionsRef.current.set('sim-technic-1', {
      hub: {
        id: 'sim-technic-1',
        name: 'Technic Hub (Demo)',
        isSimulated: true,
        isReady: true,
        isProgramRunning: true,
        hubLimit: 185,
        lastPacketHex: '07 50 50',
        packetsSent: 0,
        hubType: 'Technic Hub',
      },
      queue: [],
      inFlight: false,
    });
  }, []);

  const syncHubsState = useCallback(() => {
    setHubs(Array.from(connectionsRef.current.values()).map((c) => ({ ...c.hub })));
  }, []);

  const pump = useCallback(
    async (hubId: string) => {
      const conn = connectionsRef.current.get(hubId);
      if (!conn || !conn.hub.isReady || conn.inFlight) return;

      const limit = Math.min(conn.hub.hubLimit, 185);
      const result = PadProtocol.takeMessage(conn.queue, limit);
      if (!result) return;

      conn.queue = result.remaining;
      const hex = PadProtocol.toHex(result.data);
      conn.hub.lastPacketHex = hex;
      conn.hub.packetsSent += 1;

      if (conn.hub.isSimulated) {
        syncHubsState();
        return;
      }

      if (conn.commandChar) {
        conn.inFlight = true;
        try {
          await conn.commandChar.writeValueWithResponse(result.data.buffer as ArrayBuffer);
        } catch (err) {
          console.warn('BLE write failed:', err);
        } finally {
          conn.inFlight = false;
          syncHubsState();
          if (conn.queue.length > 0) {
            pump(hubId);
          }
        }
      }
    },
    [syncHubsState]
  );

  // Resync every 500ms just like iOS HubManager.swift
  useEffect(() => {
    const timer = setInterval(() => {
      connectionsRef.current.forEach((conn, id) => {
        if (!conn.hub.isReady || conn.queue.length > 0) return;
        const entries = Object.values(valuesRef.current);
        if (entries.length === 0) return;

        const records: ProtocolRecord[] = entries
          .filter((e) => e.control.hubs.length === 0 || e.control.hubs.includes(id))
          .map((e) => PadProtocol.toRecord(e.control, e.value));

        if (records.length > 0) {
          conn.queue = records;
          pump(id);
        }
      });
    }, 500);
    return () => clearInterval(timer);
  }, [pump]);

  const setControlValue = useCallback(
    (control: PadControl, value: number) => {
      const prev = valuesRef.current[control.id];
      if (prev && prev.value === value) return;

      const nextValues = {
        ...valuesRef.current,
        [control.id]: { control, value },
      };
      valuesRef.current = nextValues;
      setValues(nextValues);

      const record = PadProtocol.toRecord(control, value);
      connectionsRef.current.forEach((conn, hubId) => {
        if (!conn.hub.isReady) return;
        const receives = control.hubs.length === 0 || control.hubs.includes(hubId);
        if (!receives) return;
        conn.queue = PadProtocol.enqueue(record, conn.queue);
        pump(hubId);
      });
    },
    [pump]
  );

  const getValue = useCallback(
    (controlId: string) => {
      return values[controlId]?.value ?? 0;
    },
    [values]
  );

  const clearAllValues = useCallback(() => {
    const entries = Object.values(valuesRef.current);
    entries.forEach((e) => {
      const record = PadProtocol.toRecord(e.control, 0);
      connectionsRef.current.forEach((conn, hubId) => {
        if (!conn.hub.isReady) return;
        const receives = e.control.hubs.length === 0 || e.control.hubs.includes(hubId);
        if (receives) {
          conn.queue = PadProtocol.enqueue(record, conn.queue);
          pump(hubId);
        }
      });
    });
    valuesRef.current = {};
    setValues({});
  }, [pump]);

  const releaseSpringControls = useCallback(() => {
    Object.values(valuesRef.current).forEach((entry) => {
      if (entry.value !== 0) {
        if (entry.control.kind === 'button' || (isSliderKind(entry.control.kind) && entry.control.springBack)) {
          setControlValue(entry.control, 0);
        }
      }
    });
  }, [setControlValue]);

  const connectRealHub = useCallback(async () => {
    setBleError(null);
    if (!navigator.bluetooth) {
      setBleError('Twoja przeglądarka nie obsługuje Web Bluetooth. Użyj Chrome lub Edge.');
      return;
    }

    try {
      const device = await navigator.bluetooth.requestDevice({
        filters: [{ services: [PadProtocol.serviceUUID] }],
      });

      const id = device.id;
      const name = device.name || 'Pybricks Hub';

      const server = await device.gatt?.connect();
      if (!server) throw new Error('Nie udało się połączyć przez GATT.');

      const service = await server.getPrimaryService(PadProtocol.serviceUUID);
      const commandChar = await service.getCharacteristic(PadProtocol.commandUUID);
      let hubLimit = 185;

      try {
        const capChar = await service.getCharacteristic(PadProtocol.capabilitiesUUID);
        const capVal = await capChar.readValue();
        if (capVal.byteLength >= 2) {
          hubLimit = capVal.getUint8(0) | (capVal.getUint8(1) << 8);
        }
      } catch {
        // Fallback default limit
      }

      const newHub: PybricksHub = {
        id,
        name,
        isSimulated: false,
        isReady: true,
        isProgramRunning: false,
        hubLimit,
        lastPacketHex: '07 50 50',
        packetsSent: 0,
      };

      const conn: InternalHubConnection = {
        hub: newHub,
        device,
        commandChar,
        queue: [],
        inFlight: false,
      };

      connectionsRef.current.set(id, conn);

      await commandChar.startNotifications();
      commandChar.addEventListener('characteristicvaluechanged', (ev: Event) => {
        const target = ev.target as BluetoothRemoteGATTCharacteristic;
        if (target.value) {
          const running = PadProtocol.programRunning(target.value);
          if (running !== null && conn.hub.isProgramRunning !== running) {
            conn.hub.isProgramRunning = running;
            syncHubsState();
          }
        }
      });

      device.addEventListener('gattserverdisconnected', () => {
        conn.hub.isReady = false;
        conn.hub.isProgramRunning = false;
        syncHubsState();
      });

      syncHubsState();
    } catch (err: unknown) {
      if (err instanceof Error && err.name !== 'NotFoundError') {
        setBleError(err.message);
      }
    }
  }, [syncHubsState]);

  const addSimulatedHub = useCallback(
    (hubType: PybricksHub['hubType'] = 'City Hub') => {
      const id = `sim-${Date.now()}`;
      const count = Array.from(connectionsRef.current.values()).filter((c) => c.hub.isSimulated).length + 1;
      const newHub: PybricksHub = {
        id,
        name: `${hubType} #${count}`,
        isSimulated: true,
        isReady: true,
        isProgramRunning: true,
        hubLimit: 185,
        lastPacketHex: '07 50 50',
        packetsSent: 0,
        hubType,
      };
      connectionsRef.current.set(id, {
        hub: newHub,
        queue: [],
        inFlight: false,
      });
      syncHubsState();
    },
    [syncHubsState]
  );

  const disconnectHub = useCallback(
    (hubId: string) => {
      const conn = connectionsRef.current.get(hubId);
      if (!conn) return;
      if (!conn.hub.isSimulated && conn.device?.gatt?.connected) {
        conn.device.gatt.disconnect();
      }
      connectionsRef.current.delete(hubId);
      syncHubsState();
    },
    [syncHubsState]
  );

  const toggleProgram = useCallback(
    async (hubId: string) => {
      const conn = connectionsRef.current.get(hubId);
      if (!conn || !conn.hub.isReady) return;
      const nextRunning = !conn.hub.isProgramRunning;
      const cmd = nextRunning ? PadProtocol.startProgram : PadProtocol.stopProgram;

      if (conn.hub.isSimulated) {
        conn.hub.isProgramRunning = nextRunning;
        conn.hub.lastPacketHex = PadProtocol.toHex(cmd);
        conn.hub.packetsSent += 1;
        syncHubsState();
        return;
      }

      if (conn.commandChar) {
        try {
          await conn.commandChar.writeValueWithResponse(cmd.buffer as ArrayBuffer);
        } catch (err) {
          console.warn('Program toggle failed:', err);
        }
      }
    },
    [syncHubsState]
  );

  return {
    hubs,
    values,
    bleSupported,
    bleError,
    setControlValue,
    getValue,
    clearAllValues,
    releaseSpringControls,
    connectRealHub,
    addSimulatedHub,
    disconnectHub,
    toggleProgram,
  };
}
