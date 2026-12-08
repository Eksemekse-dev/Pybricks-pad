export type ControlKind = 'button' | 'toggle' | 'verticalSlider' | 'horizontalSlider';

export interface PadControl {
  id: string;
  name: string;
  kind: ControlKind;
  /** Centre of the control as a fraction of the pad size (0..1) */
  x: number;
  y: number;
  scale: number;
  color: number;
  /** Sliders only: go back to zero when released */
  springBack: boolean;
  /** Sliders only: 0...100 instead of -100...100 */
  onlyPositive: boolean;
  /** Hub IDs that receive this control. Empty means all connected hubs. */
  hubs: string[];
}

export interface ControlColor {
  id: number;
  name: string;
  hex: string;
  glow: string;
  bgSubtle: string;
  border: string;
}

export const CONTROL_COLORS: ControlColor[] = [
  { id: 0, name: 'Niebieski', hex: '#3b82f6', glow: 'rgba(59, 130, 246, 0.4)', bgSubtle: 'rgba(59, 130, 246, 0.14)', border: 'rgba(59, 130, 246, 0.45)' },
  { id: 1, name: 'Pomarańczowy', hex: '#f97316', glow: 'rgba(249, 115, 22, 0.4)', bgSubtle: 'rgba(249, 115, 22, 0.14)', border: 'rgba(249, 115, 22, 0.45)' },
  { id: 2, name: 'Czerwony', hex: '#ef4444', glow: 'rgba(239, 68, 68, 0.4)', bgSubtle: 'rgba(239, 68, 68, 0.14)', border: 'rgba(239, 68, 68, 0.45)' },
  { id: 3, name: 'Zielony', hex: '#22c55e', glow: 'rgba(34, 197, 94, 0.4)', bgSubtle: 'rgba(34, 197, 94, 0.14)', border: 'rgba(34, 197, 94, 0.45)' },
  { id: 4, name: 'Fioletowy', hex: '#a855f7', glow: 'rgba(168, 85, 247, 0.4)', bgSubtle: 'rgba(168, 85, 247, 0.14)', border: 'rgba(168, 85, 247, 0.45)' },
  { id: 5, name: 'Żółty', hex: '#eab308', glow: 'rgba(234, 179, 8, 0.4)', bgSubtle: 'rgba(234, 179, 8, 0.14)', border: 'rgba(234, 179, 8, 0.45)' },
];

export const CONTROL_KIND_TITLES: Record<ControlKind, string> = {
  button: 'Przycisk',
  toggle: 'Przełącznik',
  verticalSlider: 'Suwak pionowy',
  horizontalSlider: 'Suwak poziomy',
};

export function isSliderKind(kind: ControlKind): boolean {
  return kind === 'verticalSlider' || kind === 'horizontalSlider';
}

export function getControlRange(control: PadControl): [number, number] {
  return control.onlyPositive ? [0, 100] : [-100, 100];
}

export interface PybricksHub {
  id: string;
  name: string;
  isSimulated: boolean;
  isReady: boolean;
  isProgramRunning: boolean;
  hubLimit: number;
  lastPacketHex: string;
  packetsSent: number;
  batteryMv?: number;
  hubType?: 'City Hub' | 'Technic Hub' | 'SPIKE Essential' | 'SPIKE Prime';
}

export const DEFAULT_CONTROLS: PadControl[] = [
  {
    id: 'ctrl-gaz',
    name: 'gaz',
    kind: 'verticalSlider',
    x: 0.16,
    y: 0.54,
    scale: 1.0,
    color: 0,
    springBack: true,
    onlyPositive: false,
    hubs: [],
  },
  {
    id: 'ctrl-skret',
    name: 'skret',
    kind: 'horizontalSlider',
    x: 0.76,
    y: 0.72,
    scale: 1.0,
    color: 1,
    springBack: true,
    onlyPositive: false,
    hubs: [],
  },
  {
    id: 'ctrl-klakson',
    name: 'klakson',
    kind: 'button',
    x: 0.70,
    y: 0.28,
    scale: 1.0,
    color: 2,
    springBack: true,
    onlyPositive: false,
    hubs: [],
  },
  {
    id: 'ctrl-swiatla',
    name: 'swiatla',
    kind: 'toggle',
    x: 0.86,
    y: 0.28,
    scale: 1.0,
    color: 3,
    springBack: true,
    onlyPositive: false,
    hubs: [],
  },
];
