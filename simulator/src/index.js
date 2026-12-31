import { config as loadDotenv } from 'dotenv';
import { setTimeout as sleep } from 'node:timers/promises';
import { parseArgs } from 'node:util';
import { Device } from './device.js';
import { SCENARIOS } from './scenarios.js';

loadDotenv({ path: ['.env', '../.env'], quiet: true });

function help() {
  const names = Object.entries(SCENARIOS).map(
    ([name, { about }]) => `  ${name.padEnd(20)}${about}`,
  );
  console.log(`Usage: npm run sim -- <scenario> [--interval 5] [--duration <seconds>] [--hours 24]

${names.join('\n')}
  all                 Every scenario in turn, about 10 seconds each

Repeating scenarios run until Ctrl+C, or for --duration seconds.`);
}

async function main() {
  const { values, positionals } = parseArgs({
    allowPositionals: true,
    options: {
      interval: { type: 'string', default: '5' },
      duration: { type: 'string' },
      hours: { type: 'string', default: '24' },
      help: { type: 'boolean', default: false },
    },
  });
  const name = positionals[0];
  if (!name || values.help) return help();
  if (name !== 'all' && !SCENARIOS[name]) {
    help();
    throw new Error(`Unknown scenario "${name}"`);
  }
  const number = (key) => {
    const value = Number(values[key]);
    if (!(value > 0)) throw new Error(`--${key} must be a positive number`);
    return value;
  };
  const hours = Math.min(number('hours'), 160);
  const device = new Device({
    interval: number('interval'),
    duration: values.duration ? number('duration') : undefined,
  });
  await device.connect();
  process.once('SIGINT', () => {
    void device.disconnect().finally(() => process.exit(0));
  });

  const play = (scenario) =>
    scenario.run ? scenario.run(device, { hours }) : device.repeat(scenario.state);

  if (name === 'all') {
    device.duration = 10;
    for (const [key, scenario] of Object.entries(SCENARIOS)) {
      if (key === 'history') continue;
      console.log(`\n== ${key}: ${scenario.about}`);
      if (!device.connected) await device.connect();
      await play(scenario);
      await sleep(3000);
    }
  } else {
    console.log(`Scenario ${name}: ${SCENARIOS[name].about}`);
    await play(SCENARIOS[name]);
  }
  if (device.connected) await device.disconnect();
}

main().catch((error) => {
  console.error(error.message);
  process.exit(1);
});
