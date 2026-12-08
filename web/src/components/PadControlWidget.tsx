import React, { useRef, useState } from 'react';
import { PadControl, CONTROL_COLORS, getControlRange, isSliderKind } from '../types/pad';
import { Sliders, Move } from 'lucide-react';

interface PadControlWidgetProps {
  control: PadControl;
  value: number;
  editing: boolean;
  canvasSize: { width: number; height: number };
  onChangeValue: (val: number) => void;
  onMove: (x: number, y: number) => void;
  onSelect: () => void;
}

export const PadControlWidget: React.FC<PadControlWidgetProps> = ({
  control,
  value,
  editing,
  canvasSize,
  onChangeValue,
  onMove,
  onSelect,
}) => {
  const color = CONTROL_COLORS[control.color] || CONTROL_COLORS[0];
  const [isActive, setIsActive] = useState(false);
  const dragStartRef = useRef<{
    clientX: number;
    clientY: number;
    startX: number;
    startY: number;
    moved: boolean;
  } | null>(null);

  const sliderRef = useRef<HTMLDivElement | null>(null);

  // Dimensions scaled by control.scale
  const scale = control.scale || 1;
  const isSlider = isSliderKind(control.kind);

  // Dragging in edit mode
  const handleEditPointerDown = (e: React.PointerEvent) => {
    if (!editing) return;
    e.stopPropagation();
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    dragStartRef.current = {
      clientX: e.clientX,
      clientY: e.clientY,
      startX: control.x,
      startY: control.y,
      moved: false,
    };
  };

  const handleEditPointerMove = (e: React.PointerEvent) => {
    if (!editing || !dragStartRef.current || canvasSize.width === 0 || canvasSize.height === 0) return;
    const dx = e.clientX - dragStartRef.current.clientX;
    const dy = e.clientY - dragStartRef.current.clientY;
    if (Math.abs(dx) > 4 || Math.abs(dy) > 4) {
      dragStartRef.current.moved = true;
    }
    const nextX = Math.max(0.06, Math.min(0.94, dragStartRef.current.startX + dx / canvasSize.width));
    const nextY = Math.max(0.08, Math.min(0.92, dragStartRef.current.startY + dy / canvasSize.height));
    onMove(nextX, nextY);
  };

  const handleEditPointerUp = (e: React.PointerEvent) => {
    if (!editing || !dragStartRef.current) return;
    e.stopPropagation();
    const wasTap = !dragStartRef.current.moved;
    dragStartRef.current = null;
    if (wasTap) {
      onSelect();
    }
  };

  // Live mode interactions
  const updateSliderFromPointer = (clientX: number, clientY: number) => {
    const el = sliderRef.current;
    if (!el) return;
    const rect = el.getBoundingClientRect();
    const [low, high] = getControlRange(control);

    let fraction = 0;
    if (control.kind === 'verticalSlider') {
      // Top = high, Bottom = low
      const rel = (rect.bottom - clientY) / rect.height;
      fraction = Math.max(0, Math.min(1, rel));
    } else {
      // Left = low, Right = high
      const rel = (clientX - rect.left) / rect.width;
      fraction = Math.max(0, Math.min(1, rel));
    }

    const mapped = Math.round(low + fraction * (high - low));
    // Snap near zero if range is -100..100
    const finalVal = low < 0 && Math.abs(mapped) <= 4 ? 0 : mapped;
    onChangeValue(finalVal);
  };

  const handleSliderDown = (e: React.PointerEvent) => {
    if (editing) return;
    e.stopPropagation();
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    setIsActive(true);
    updateSliderFromPointer(e.clientX, e.clientY);
  };

  const handleSliderMove = (e: React.PointerEvent) => {
    if (editing || !isActive) return;
    updateSliderFromPointer(e.clientX, e.clientY);
  };

  const handleSliderUp = (e: React.PointerEvent) => {
    if (editing || !isActive) return;
    e.stopPropagation();
    setIsActive(false);
    if (control.springBack) {
      onChangeValue(0);
    }
  };

  const handleButtonDown = (e: React.PointerEvent) => {
    if (editing) return;
    e.stopPropagation();
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
    setIsActive(true);
    if (control.kind === 'button') {
      onChangeValue(1);
    } else if (control.kind === 'toggle') {
      onChangeValue(value === 0 ? 1 : 0);
    }
  };

  const handleButtonUp = (e: React.PointerEvent) => {
    if (editing) return;
    e.stopPropagation();
    setIsActive(false);
    if (control.kind === 'button') {
      onChangeValue(0);
    }
  };

  const posStyle: React.CSSProperties = {
    left: `${control.x * 100}%`,
    top: `${control.y * 100}%`,
    transform: `translate(-50%, -50%) scale(${scale})`,
  };

  if (isSlider) {
    const isVert = control.kind === 'verticalSlider';
    const [low, high] = getControlRange(control);
    const pct = ((value - low) / (high - low)) * 100;
    const zeroPct = ((0 - low) / (high - low)) * 100;

    return (
      <div
        style={posStyle}
        onPointerDown={editing ? handleEditPointerDown : undefined}
        onPointerMove={editing ? handleEditPointerMove : undefined}
        onPointerUp={editing ? handleEditPointerUp : undefined}
        className={`absolute touch-none select-none flex flex-col items-center gap-2 ${
          editing ? 'cursor-grab active:cursor-grabbing z-20' : 'z-10'
        }`}
      >
        <div
          ref={sliderRef}
          onPointerDown={!editing ? handleSliderDown : undefined}
          onPointerMove={!editing ? handleSliderMove : undefined}
          onPointerUp={!editing ? handleSliderUp : undefined}
          onPointerCancel={!editing ? handleSliderUp : undefined}
          className={`relative rounded-2xl border backdrop-blur-md transition-shadow duration-150 ${
            isVert ? 'w-20 h-56' : 'w-56 h-20'
          } ${
            editing
              ? 'border-dashed border-amber-400/80 bg-slate-900/90 shadow-[0_0_20px_rgba(251,191,36,0.18)]'
              : isActive
              ? 'bg-slate-900/90 shadow-lg'
              : 'bg-slate-900/75 hover:bg-slate-900/85'
          }`}
          style={{
            borderColor: editing ? undefined : isActive ? color.hex : color.border,
            boxShadow: !editing && isActive ? `0 0 24px ${color.glow}` : undefined,
          }}
        >
          {/* Track center tick line */}
          {low < 0 && (
            <div
              className={`absolute bg-slate-600/50 pointer-events-none ${
                isVert ? 'left-3 right-3 h-px' : 'top-3 bottom-3 w-px'
              }`}
              style={isVert ? { bottom: `${zeroPct}%` } : { left: `${zeroPct}%` }}
            />
          )}

          {/* Fill bar from zero to current value */}
          {isVert ? (
            <div
              className="absolute left-2 right-2 rounded-lg pointer-events-none transition-[height,bottom] duration-75"
              style={{
                backgroundColor: color.bgSubtle,
                border: `1px solid ${color.border}`,
                bottom: `${Math.min(pct, zeroPct)}%`,
                height: `${Math.abs(pct - zeroPct)}%`,
              }}
            />
          ) : (
            <div
              className="absolute top-2 bottom-2 rounded-lg pointer-events-none transition-[width,left] duration-75"
              style={{
                backgroundColor: color.bgSubtle,
                border: `1px solid ${color.border}`,
                left: `${Math.min(pct, zeroPct)}%`,
                width: `${Math.abs(pct - zeroPct)}%`,
              }}
            />
          )}

          {/* Thumb handle */}
          <div
            className={`absolute pointer-events-none rounded-xl flex items-center justify-center shadow-md transition-transform duration-75 ${
              isVert ? 'left-2 right-2 h-9 -translate-y-1/2' : 'top-2 bottom-2 w-9 -translate-x-1/2'
            }`}
            style={{
              backgroundColor: color.hex,
              ...(isVert
                ? { bottom: `calc(${Math.max(10, Math.min(90, pct))}% - 18px)` }
                : { left: `${Math.max(10, Math.min(90, pct))}%` }),
            }}
          >
            <div className={`bg-white/60 rounded-full ${isVert ? 'w-8 h-1' : 'h-8 w-1'}`} />
          </div>

          {editing && (
            <div className="absolute -top-2.5 -right-2.5 w-6 h-6 rounded-full bg-amber-400 text-slate-950 flex items-center justify-center shadow">
              <Move className="w-3.5 h-3.5" />
            </div>
          )}
        </div>

        {/* Label + live value readout */}
        <div className="flex items-center gap-1.5 px-2.5 py-0.5 rounded-md bg-slate-950/80 border border-slate-800/80 text-xs">
          <span className="font-semibold text-slate-200 tracking-tight">{control.name}</span>
          <span className="font-mono text-[11px] font-medium" style={{ color: color.hex }}>
            {value}
          </span>
        </div>
      </div>
    );
  }

  // Button or Toggle
  const isPressed = value !== 0;

  return (
    <div
      style={posStyle}
      onPointerDown={editing ? handleEditPointerDown : handleButtonDown}
      onPointerMove={editing ? handleEditPointerMove : undefined}
      onPointerUp={editing ? handleEditPointerUp : handleButtonUp}
      onPointerCancel={!editing ? handleButtonUp : undefined}
      className={`absolute touch-none select-none flex flex-col items-center gap-2 ${
        editing ? 'cursor-grab active:cursor-grabbing z-20' : 'cursor-pointer z-10'
      }`}
    >
      <div
        className={`relative w-24 h-24 rounded-2xl border flex flex-col items-center justify-center transition-all duration-100 ${
          editing
            ? 'border-dashed border-amber-400/80 bg-slate-900/90 shadow-[0_0_20px_rgba(251,191,36,0.18)]'
            : isPressed
            ? 'scale-95'
            : 'hover:brightness-110'
        }`}
        style={{
          backgroundColor: editing ? undefined : isPressed ? color.hex : color.bgSubtle,
          borderColor: editing ? undefined : isPressed ? color.hex : color.border,
          boxShadow: !editing && isPressed ? `0 0 28px ${color.glow}` : '0 8px 20px rgba(0,0,0,0.4)',
        }}
      >
        {control.kind === 'toggle' && (
          <div
            className={`absolute top-2.5 right-2.5 w-2.5 h-2.5 rounded-full transition-colors ${
              isPressed ? 'bg-white shadow-[0_0_8px_#fff]' : 'bg-slate-600'
            }`}
          />
        )}

        <span
          className={`text-sm font-bold tracking-tight text-center px-2 break-all leading-tight ${
            isPressed && !editing ? 'text-white' : 'text-slate-100'
          }`}
        >
          {control.name}
        </span>

        <span
          className={`mt-1 text-[10px] uppercase font-mono tracking-wider ${
            isPressed && !editing ? 'text-white/80' : 'text-slate-400'
          }`}
        >
          {control.kind === 'toggle' ? (isPressed ? 'ON' : 'OFF') : isPressed ? '1' : '0'}
        </span>

        {editing && (
          <div className="absolute -top-2.5 -right-2.5 w-6 h-6 rounded-full bg-amber-400 text-slate-950 flex items-center justify-center shadow">
            <Sliders className="w-3.5 h-3.5" />
          </div>
        )}
      </div>
    </div>
  );
};
