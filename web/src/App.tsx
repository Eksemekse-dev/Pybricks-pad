import React, { useState, useRef, useEffect } from 'react';
import { usePadStore } from './hooks/usePadStore';
import { useHubManager } from './hooks/useHubManager';
import { PadControl, ControlKind } from './types/pad';
import { PadProtocol } from './utils/padProtocol';
import { PadControlWidget } from './components/PadControlWidget';
import { ControlSettingsModal } from './components/ControlSettingsModal';
import { CodeModal } from './components/CodeModal';
import { HubsModal } from './components/HubsModal';
import { RepoReleaseModal } from './components/RepoReleaseModal';
import {
  Bluetooth,
  Code2,
  Pencil,
  Check,
  Plus,
  Play,
  Square,
  RotateCcw,
  Package,
  Radio,
  SlidersHorizontal,
  SlidersVertical,
  CircleDot,
  ToggleLeft,
} from 'lucide-react';

export default function App() {
  const { controls, uniqueName, addControl, updateControl, deleteControl, resetToDefault } =
    usePadStore();
  const {
    hubs,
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
  } = useHubManager();

  const [editing, setEditing] = useState(false);
  const [selectedControl, setSelectedControl] = useState<PadControl | null>(null);
  const [showHubs, setShowHubs] = useState(false);
  const [showCode, setShowCode] = useState(false);
  const [showRepo, setShowRepo] = useState(false);
  const [showAddMenu, setShowAddMenu] = useState(false);

  const canvasRef = useRef<HTMLDivElement | null>(null);
  const [canvasSize, setCanvasSize] = useState({ width: 1000, height: 600 });

  useEffect(() => {
    const updateSize = () => {
      if (canvasRef.current) {
        const rect = canvasRef.current.getBoundingClientRect();
        setCanvasSize({ width: rect.width, height: rect.height });
      }
    };
    updateSize();
    window.addEventListener('resize', updateSize);
    return () => window.removeEventListener('resize', updateSize);
  }, []);

  // Release spring-back controls when tab loses focus (matches iOS scenePhase inactive)
  useEffect(() => {
    const onBlur = () => releaseSpringControls();
    window.addEventListener('blur', onBlur);
    return () => window.removeEventListener('blur', onBlur);
  }, [releaseSpringControls]);

  const toggleEditMode = () => {
    if (!editing) {
      clearAllValues();
      setShowAddMenu(false);
    }
    setEditing((prev) => !prev);
  };

  const handleAddControl = (kind: ControlKind) => {
    const created = addControl(kind);
    setShowAddMenu(false);
    if (created) {
      setSelectedControl(created);
    }
  };

  const readyHubs = hubs.filter((h) => h.isReady);
  const primaryHub = readyHubs[0];
  const anyRunning = readyHubs.some((h) => h.isProgramRunning);

  return (
    <div className="h-screen w-screen flex flex-col bg-[#080b12] text-slate-100 overflow-hidden select-none">
      {/* Top Controller Toolbar */}
      <header className="h-14 px-3 sm:px-5 border-b border-slate-800/80 bg-slate-950/90 backdrop-blur-md flex items-center justify-between gap-2 z-30 shrink-0">
        {/* Left: Brand & Hub Status */}
        <div className="flex items-center gap-2.5">
          <div className="w-8 h-8 rounded-lg bg-gradient-to-br from-blue-500 to-indigo-600 flex items-center justify-center shadow-lg shadow-blue-500/20">
            <Radio className="w-4 h-4 text-white" />
          </div>
          <div className="hidden sm:block">
            <h1 className="text-sm font-extrabold tracking-tight text-white leading-none">
              Pybricks-Pad
            </h1>
            <span className="text-[10px] font-mono text-slate-400">
              {readyHubs.length > 0
                ? `${readyHubs.length} ${readyHubs.length === 1 ? 'hub połączony' : 'huby połączone'}`
                : 'Brak połączenia'}
            </span>
          </div>

          <button
            onClick={() => setShowHubs(true)}
            className={`ml-1 sm:ml-3 inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl border text-xs font-semibold transition-colors ${
              readyHubs.length > 0
                ? 'bg-emerald-500/10 border-emerald-500/30 text-emerald-300 hover:bg-emerald-500/20'
                : 'bg-slate-900 border-slate-700 text-slate-300 hover:bg-slate-800'
            }`}
          >
            <Bluetooth className="w-3.5 h-3.5" />
            <span>Huby ({readyHubs.length})</span>
          </button>

          {primaryHub && (
            <button
              onClick={() => toggleProgram(primaryHub.id)}
              title={anyRunning ? 'Zatrzymaj program' : 'Uruchom program'}
              className={`inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl border text-xs font-semibold transition-colors ${
                anyRunning
                  ? 'bg-red-500/15 border-red-500/35 text-red-300 hover:bg-red-500/25'
                  : 'bg-emerald-500/15 border-emerald-500/35 text-emerald-300 hover:bg-emerald-500/25'
              }`}
            >
              {anyRunning ? (
                <>
                  <Square className="w-3 h-3 fill-current" />
                  <span className="hidden md:inline">Stop</span>
                </>
              ) : (
                <>
                  <Play className="w-3 h-3 fill-current" />
                  <span className="hidden md:inline">Start</span>
                </>
              )}
            </button>
          )}
        </div>

        {/* Center/Right: Actions */}
        <div className="flex items-center gap-2">
          {editing && (
            <>
              <div className="relative">
                <button
                  onClick={() => setShowAddMenu((prev) => !prev)}
                  disabled={controls.length >= PadProtocol.maxControls}
                  className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl bg-blue-600 hover:bg-blue-500 disabled:opacity-40 text-white text-xs font-semibold shadow-lg shadow-blue-500/20 transition-colors"
                >
                  <Plus className="w-3.5 h-3.5" />
                  <span>Dodaj</span>
                </button>

                {showAddMenu && (
                  <div className="absolute right-0 mt-2 w-48 rounded-xl bg-slate-900 border border-slate-700 shadow-2xl p-1.5 z-50">
                    <button
                      onClick={() => handleAddControl('button')}
                      className="w-full flex items-center gap-2.5 px-3 py-2 rounded-lg text-xs font-medium text-slate-200 hover:bg-slate-800 text-left"
                    >
                      <CircleDot className="w-4 h-4 text-blue-400" />
                      Przycisk
                    </button>
                    <button
                      onClick={() => handleAddControl('toggle')}
                      className="w-full flex items-center gap-2.5 px-3 py-2 rounded-lg text-xs font-medium text-slate-200 hover:bg-slate-800 text-left"
                    >
                      <ToggleLeft className="w-4 h-4 text-emerald-400" />
                      Przełącznik
                    </button>
                    <button
                      onClick={() => handleAddControl('verticalSlider')}
                      className="w-full flex items-center gap-2.5 px-3 py-2 rounded-lg text-xs font-medium text-slate-200 hover:bg-slate-800 text-left"
                    >
                      <SlidersVertical className="w-4 h-4 text-orange-400" />
                      Suwak pionowy
                    </button>
                    <button
                      onClick={() => handleAddControl('horizontalSlider')}
                      className="w-full flex items-center gap-2.5 px-3 py-2 rounded-lg text-xs font-medium text-slate-200 hover:bg-slate-800 text-left"
                    >
                      <SlidersHorizontal className="w-4 h-4 text-purple-400" />
                      Suwak poziomy
                    </button>
                  </div>
                )}
              </div>

              <button
                onClick={resetToDefault}
                title="Przywróć domyślny układ (auto)"
                className="p-2 rounded-xl bg-slate-900 border border-slate-800 text-slate-300 hover:text-white hover:bg-slate-800 transition-colors"
              >
                <RotateCcw className="w-3.5 h-3.5" />
              </button>
            </>
          )}

          <button
            onClick={toggleEditMode}
            className={`inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl border text-xs font-semibold transition-colors ${
              editing
                ? 'bg-amber-400 border-amber-300 text-slate-950 shadow-lg shadow-amber-400/20'
                : 'bg-slate-900 border-slate-700 text-slate-200 hover:bg-slate-800'
            }`}
          >
            {editing ? (
              <>
                <Check className="w-3.5 h-3.5" />
                <span>Gotowe</span>
              </>
            ) : (
              <>
                <Pencil className="w-3.5 h-3.5" />
                <span className="hidden sm:inline">Edytuj</span>
              </>
            )}
          </button>

          <button
            onClick={() => setShowCode(true)}
            className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl bg-slate-900 hover:bg-slate-800 border border-slate-700 text-slate-200 text-xs font-semibold transition-colors"
          >
            <Code2 className="w-3.5 h-3.5 text-emerald-400" />
            <span className="hidden sm:inline">Kod</span>
          </button>

          <button
            onClick={() => setShowRepo(true)}
            className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-xl bg-slate-900 hover:bg-slate-800 border border-slate-700 text-slate-200 text-xs font-semibold transition-colors"
            title="Firmware i repozytorium GitHub"
          >
            <Package className="w-3.5 h-3.5 text-purple-400" />
            <span className="hidden lg:inline">Firmware</span>
          </button>
        </div>
      </header>

      {/* Main Pad Canvas */}
      <main
        ref={canvasRef}
        onClick={() => showAddMenu && setShowAddMenu(false)}
        className="relative flex-1 overflow-hidden bg-[radial-gradient(ellipse_at_top,_rgba(30,41,59,0.55),_rgba(8,11,18,1))]"
      >
        {/* Subtle technical grid */}
        <div
          className="absolute inset-0 pointer-events-none opacity-25"
          style={{
            backgroundImage:
              'radial-gradient(rgba(148, 163, 184, 0.28) 1px, transparent 1px)',
            backgroundSize: '28px 28px',
          }}
        />

        {editing && (
          <div className="absolute top-3 left-1/2 -translate-x-1/2 z-20 px-3.5 py-1.5 rounded-full bg-amber-400/10 border border-amber-400/30 text-amber-300 text-xs font-medium pointer-events-none backdrop-blur-sm">
            Tryb edycji: przeciągaj elementy lub kliknij element, aby zmienić nazwę i ustawienia
          </div>
        )}

        {controls.map((control) => (
          <PadControlWidget
            key={control.id}
            control={control}
            value={getValue(control.id)}
            editing={editing}
            canvasSize={canvasSize}
            onChangeValue={(val) => setControlValue(control, val)}
            onMove={(x, y) => updateControl({ ...control, x, y })}
            onSelect={() => setSelectedControl(control)}
          />
        ))}
      </main>

      {/* Live BLE Packet Telemetry Bar */}
      <footer className="h-9 px-4 border-t border-slate-800/80 bg-slate-950/95 flex items-center justify-between text-[11px] font-mono text-slate-400 shrink-0">
        <div className="flex items-center gap-3 truncate">
          <span className="text-slate-500">BLE HEX:</span>
          <span className="text-blue-400 font-semibold">
            {primaryHub ? primaryHub.lastPacketHex : '—'}
          </span>
          {primaryHub && (
            <span className="hidden sm:inline text-slate-500">
              ({primaryHub.packetsSent} pakietów • {primaryHub.name})
            </span>
          )}
        </div>
        <div className="flex items-center gap-3 shrink-0">
          <span>
            Elementy: {controls.length}/{PadProtocol.maxControls}
          </span>
          <span className="hidden md:inline text-emerald-400">gałąź: phonepad-dev</span>
        </div>
      </footer>

      {/* Modals */}
      {selectedControl && (
        <ControlSettingsModal
          control={selectedControl}
          hubs={hubs}
          uniqueName={uniqueName}
          onSave={updateControl}
          onDelete={deleteControl}
          onClose={() => setSelectedControl(null)}
        />
      )}

      {showCode && <CodeModal controls={controls} onClose={() => setShowCode(false)} />}

      {showHubs && (
        <HubsModal
          hubs={hubs}
          bleSupported={bleSupported}
          bleError={bleError}
          onConnectReal={connectRealHub}
          onAddSimulated={addSimulatedHub}
          onDisconnect={disconnectHub}
          onToggleProgram={toggleProgram}
          onClose={() => setShowHubs(false)}
        />
      )}

      {showRepo && <RepoReleaseModal onClose={() => setShowRepo(false)} />}
    </div>
  );
}
