import React, { useState } from 'react';
import {
  PadControl,
  CONTROL_COLORS,
  CONTROL_KIND_TITLES,
  ControlKind,
  PybricksHub,
  isSliderKind,
} from '../types/pad';
import { PadProtocol } from '../utils/padProtocol';
import { X, Trash2, Check } from 'lucide-react';

interface ControlSettingsModalProps {
  control: PadControl;
  hubs: PybricksHub[];
  uniqueName: (wanted: string, excludingId?: string) => string;
  onSave: (updated: PadControl) => void;
  onDelete: (id: string) => void;
  onClose: () => void;
}

export const ControlSettingsModal: React.FC<ControlSettingsModalProps> = ({
  control,
  hubs,
  uniqueName,
  onSave,
  onDelete,
  onClose,
}) => {
  const [draft, setDraft] = useState<PadControl>({ ...control });

  const handleNameChange = (val: string) => {
    setDraft((prev) => ({ ...prev, name: PadProtocol.clipName(val) }));
  };

  const handleSave = (e: React.FormEvent) => {
    e.preventDefault();
    const finalName = uniqueName(draft.name, draft.id);
    onSave({ ...draft, name: finalName });
    onClose();
  };

  const toggleHubTarget = (hubId: string) => {
    setDraft((prev) => {
      const exists = prev.hubs.includes(hubId);
      const nextHubs = exists ? prev.hubs.filter((h) => h !== hubId) : [...prev.hubs, hubId];
      return { ...prev, hubs: nextHubs };
    });
  };

  const slider = isSliderKind(draft.kind);

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/70 backdrop-blur-sm p-4">
      <div className="w-full max-w-md rounded-2xl bg-slate-900 border border-slate-700/80 shadow-2xl overflow-hidden">
        <div className="flex items-center justify-between px-5 py-4 border-b border-slate-800">
          <div>
            <h2 className="text-base font-bold text-slate-100">Ustawienia elementu</h2>
            <p className="text-xs text-slate-400">Nazwa łączy element z kodem Pythona na hubie</p>
          </div>
          <button
            onClick={onClose}
            className="p-1.5 rounded-lg text-slate-400 hover:text-white hover:bg-slate-800 transition-colors"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        <form onSubmit={handleSave} className="p-5 space-y-4 max-h-[75vh] overflow-y-auto">
          <div>
            <label className="block text-xs font-semibold uppercase tracking-wider text-slate-400 mb-1.5">
              Nazwa w Pythonie (maks. 16 bajtów)
            </label>
            <input
              type="text"
              value={draft.name}
              onChange={(e) => handleNameChange(e.target.value)}
              placeholder="np. gaz"
              className="w-full px-3.5 py-2.5 rounded-xl bg-slate-950 border border-slate-700 text-slate-100 font-mono text-sm focus:outline-none focus:border-blue-500"
            />
          </div>

          <div>
            <label className="block text-xs font-semibold uppercase tracking-wider text-slate-400 mb-1.5">
              Typ elementu
            </label>
            <div className="grid grid-cols-2 gap-2">
              {(Object.keys(CONTROL_KIND_TITLES) as ControlKind[]).map((kind) => (
                <button
                  type="button"
                  key={kind}
                  onClick={() => setDraft((prev) => ({ ...prev, kind }))}
                  className={`px-3 py-2 rounded-xl border text-xs font-semibold text-left transition-all ${
                    draft.kind === kind
                      ? 'bg-blue-500/20 border-blue-500 text-blue-300'
                      : 'bg-slate-950 border-slate-800 text-slate-300 hover:border-slate-700'
                  }`}
                >
                  {CONTROL_KIND_TITLES[kind]}
                </button>
              ))}
            </div>
          </div>

          <div>
            <label className="block text-xs font-semibold uppercase tracking-wider text-slate-400 mb-1.5">
              Kolor
            </label>
            <div className="flex items-center gap-2.5">
              {CONTROL_COLORS.map((c) => (
                <button
                  type="button"
                  key={c.id}
                  onClick={() => setDraft((prev) => ({ ...prev, color: c.id }))}
                  className={`w-8 h-8 rounded-full flex items-center justify-center transition-transform ${
                    draft.color === c.id ? 'ring-2 ring-white ring-offset-2 ring-offset-slate-900 scale-110' : 'opacity-75 hover:opacity-100'
                  }`}
                  style={{ backgroundColor: c.hex }}
                  title={c.name}
                >
                  {draft.color === c.id && <Check className="w-4 h-4 text-white" />}
                </button>
              ))}
            </div>
          </div>

          <div>
            <div className="flex items-center justify-between mb-1">
              <label className="text-xs font-semibold uppercase tracking-wider text-slate-400">
                Rozmiar
              </label>
              <span className="font-mono text-xs text-slate-300">{Math.round(draft.scale * 100)}%</span>
            </div>
            <input
              type="range"
              min="0.7"
              max="1.5"
              step="0.05"
              value={draft.scale}
              onChange={(e) => setDraft((prev) => ({ ...prev, scale: parseFloat(e.target.value) }))}
              className="w-full accent-blue-500"
            />
          </div>

          {slider && (
            <div className="space-y-2.5 pt-1">
              <label className="flex items-center justify-between p-3 rounded-xl bg-slate-950 border border-slate-800 cursor-pointer">
                <div>
                  <span className="block text-sm font-medium text-slate-200">Odbija do zera</span>
                  <span className="text-xs text-slate-400">Wraca na 0 po puszczeniu palca</span>
                </div>
                <input
                  type="checkbox"
                  checked={draft.springBack}
                  onChange={(e) => setDraft((prev) => ({ ...prev, springBack: e.target.checked }))}
                  className="w-4 h-4 accent-blue-500"
                />
              </label>

              <label className="flex items-center justify-between p-3 rounded-xl bg-slate-950 border border-slate-800 cursor-pointer">
                <div>
                  <span className="block text-sm font-medium text-slate-200">Zakres 0…100</span>
                  <span className="text-xs text-slate-400">Zamiast dwukierunkowego -100…100</span>
                </div>
                <input
                  type="checkbox"
                  checked={draft.onlyPositive}
                  onChange={(e) => setDraft((prev) => ({ ...prev, onlyPositive: e.target.checked }))}
                  className="w-4 h-4 accent-blue-500"
                />
              </label>
            </div>
          )}

          {hubs.length > 0 && (
            <div>
              <label className="block text-xs font-semibold uppercase tracking-wider text-slate-400 mb-1.5">
                Docelowe huby (puste = wszystkie)
              </label>
              <div className="space-y-1.5">
                {hubs.map((hub) => {
                  const selected = draft.hubs.includes(hub.id);
                  return (
                    <button
                      type="button"
                      key={hub.id}
                      onClick={() => toggleHubTarget(hub.id)}
                      className={`w-full flex items-center justify-between px-3 py-2 rounded-xl border text-xs transition-colors ${
                        selected
                          ? 'bg-blue-500/15 border-blue-500/60 text-blue-200'
                          : 'bg-slate-950 border-slate-800 text-slate-400 hover:text-slate-200'
                      }`}
                    >
                      <span className="font-medium">{hub.name}</span>
                      <span className="font-mono">{selected ? 'Wybrany' : 'Domyślnie'}</span>
                    </button>
                  );
                })}
              </div>
            </div>
          )}

          <div className="flex items-center justify-between pt-3 border-t border-slate-800">
            <button
              type="button"
              onClick={() => {
                onDelete(control.id);
                onClose();
              }}
              className="inline-flex items-center gap-1.5 px-3 py-2 rounded-xl text-xs font-semibold text-red-400 hover:bg-red-500/10 transition-colors"
            >
              <Trash2 className="w-4 h-4" />
              Usuń
            </button>

            <div className="flex items-center gap-2">
              <button
                type="button"
                onClick={onClose}
                className="px-4 py-2 rounded-xl text-xs font-semibold text-slate-300 hover:bg-slate-800 transition-colors"
              >
                Anuluj
              </button>
              <button
                type="submit"
                className="px-4 py-2 rounded-xl text-xs font-semibold bg-blue-600 hover:bg-blue-500 text-white shadow-lg shadow-blue-500/20 transition-colors"
              >
                Zapisz
              </button>
            </div>
          </div>
        </form>
      </div>
    </div>
  );
};
