import { useState, useEffect, useCallback } from 'react';
import { PadControl, DEFAULT_CONTROLS, ControlKind } from '../types/pad';
import { PadProtocol } from '../utils/padProtocol';

const STORAGE_KEY = 'pybricks.pad.controls.v1';

export function usePadStore() {
  const [controls, setControls] = useState<PadControl[]>(() => {
    try {
      const saved = localStorage.getItem(STORAGE_KEY);
      if (saved) {
        const parsed = JSON.parse(saved);
        if (Array.isArray(parsed) && parsed.length > 0) {
          return parsed;
        }
      }
    } catch {
      // ignore storage errors
    }
    return DEFAULT_CONTROLS;
  });

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(controls));
    } catch {
      // ignore storage errors
    }
  }, [controls]);

  const uniqueName = useCallback(
    (wanted: string, excludingId?: string): string => {
      const taken = new Set(controls.filter((c) => c.id !== excludingId).map((c) => c.name));
      const base = PadProtocol.clipName(wanted.trim() || 'przycisk');
      let name = base;
      let num = 2;
      const encoder = new TextEncoder();
      while (taken.has(name)) {
        let stem = base;
        while (encoder.encode(stem + num).length > PadProtocol.maxNameBytes) {
          stem = stem.slice(0, -1);
        }
        name = `${stem}${num}`;
        num += 1;
      }
      return name;
    },
    [controls]
  );

  const addControl = useCallback(
    (kind: ControlKind = 'button') => {
      if (controls.length >= PadProtocol.maxControls) return null;
      const baseName =
        kind === 'button'
          ? 'przycisk'
          : kind === 'toggle'
          ? 'przelacznik'
          : 'suwak';
      const newControl: PadControl = {
        id: `ctrl-${Date.now()}-${Math.random().toString(36).slice(2, 6)}`,
        name: uniqueName(baseName),
        kind,
        x: 0.5,
        y: 0.5,
        scale: 1.0,
        color: controls.length % 6,
        springBack: true,
        onlyPositive: false,
        hubs: [],
      };
      setControls((prev) => [...prev, newControl]);
      return newControl;
    },
    [controls.length, uniqueName]
  );

  const updateControl = useCallback((updated: PadControl) => {
    setControls((prev) => prev.map((c) => (c.id === updated.id ? updated : c)));
  }, []);

  const deleteControl = useCallback((id: string) => {
    setControls((prev) => prev.filter((c) => c.id !== id));
  }, []);

  const resetToDefault = useCallback(() => {
    setControls(DEFAULT_CONTROLS);
  }, []);

  const loadPreset = useCallback((preset: PadControl[]) => {
    setControls(preset);
  }, []);

  return {
    controls,
    uniqueName,
    addControl,
    updateControl,
    deleteControl,
    resetToDefault,
    loadPreset,
  };
}
