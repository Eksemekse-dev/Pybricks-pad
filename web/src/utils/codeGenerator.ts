import { PadControl, getControlRange, isSliderKind } from '../types/pad';

function quotePython(text: string): string {
  const escaped = text.replace(/\\/g, '\\\\').replace(/"/g, '\\"');
  return `"${escaped}"`;
}

export function generatePybricksProgram(controls: PadControl[]): string {
  const lines: string[] = [
    'from pybricks.iodevices import PhonePad',
    'from pybricks.pupdevices import Motor',
    'from pybricks.parameters import Port',
    'from pybricks.tools import wait',
    '',
    '# required=True: program czeka na telefon.',
    '# required=False: dziala tez bez telefonu.',
    'pad = PhonePad(required=False)',
    '# motor = Motor(Port.A)',
    '',
  ];

  const buttons = controls.filter((c) => !isSliderKind(c.kind));
  buttons.forEach((control, index) => {
    const name = quotePython(control.name);
    lines.push(
      `@pad.on_press(${name})`,
      `def press_${index}():`,
      `    print(${name}, "wcisniety")`,
      '',
      `@pad.on_release(${name})`,
      `def release_${index}():`,
      '    pass  # np. motor.stop()',
      ''
    );
  });

  const sliders = controls.filter((c) => isSliderKind(c.kind));
  lines.push('while True:', '    pad.update()');
  sliders.forEach((control, index) => {
    const [low, high] = getControlRange(control);
    lines.push(
      `    slider_${index} = pad.value(${quotePython(control.name)})  # ${low}..${high}`,
      `    # motor.dc(slider_${index})`
    );
  });
  lines.push('    wait(10)');

  return lines.join('\n') + '\n';
}
