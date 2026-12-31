import mqtt from 'mqtt';
import { setTimeout as sleep } from 'node:timers/promises';
import { snapshot } from './payloads.js';

const LOCAL_HOSTS = ['localhost', '127.0.0.1', '[::1]', 'mosquitto', 'host.docker.internal'];

/** Simulated data must never reach anything but a local development broker. */
export function assertLocal(url, nodeEnv) {
  if (nodeEnv === 'production' || nodeEnv === 'staging') {
    throw new Error(`The simulator does not run when NODE_ENV is ${nodeEnv}`);
  }
  const { hostname } = new URL(url);
  if (!LOCAL_HOSTS.includes(hostname)) {
    throw new Error(`The simulator only connects to a local broker, not ${hostname}`);
  }
}

export class Device {
  constructor({ interval, duration, env = process.env }) {
    this.url = env.SIMULATOR_MQTT_URL || 'mqtt://localhost:1883';
    assertLocal(this.url, env.NODE_ENV);
    this.id = env.SIMULATOR_CONTROLLER_ID || 'FIRE-001';
    this.password = env.SIMULATOR_MQTT_PASSWORD;
    const tenant = env.SIMULATOR_TENANT_ID || '11111111-1111-4111-8111-111111111111';
    const site = env.SIMULATOR_SITE_ID || '22222222-2222-4222-8222-222222222222';
    this.prefix = `saark/v1/${tenant}/${site}/fire/${this.id}`;
    this.interval = interval;
    this.duration = duration;
    this.connected = false;
  }

  log(text) {
    console.log(`[${new Date().toLocaleTimeString()}] ${text}`);
  }

  pause(seconds) {
    return sleep(seconds * 1000);
  }

  status(state) {
    return JSON.stringify({ schemaVersion: 1, simulated: true, controllerId: this.id, state });
  }

  async connect() {
    this.client = await mqtt.connectAsync(
      this.url,
      {
        username: this.id,
        password: this.password,
        reconnectPeriod: 2000,
        will: { topic: `${this.prefix}/status`, payload: this.status('OFFLINE'), qos: 1 },
      },
      false,
    );
    this.client.on('error', (error) => this.log(`MQTT error: ${error.message}`));
    this.connected = true;
    await this.client.publishAsync(`${this.prefix}/status`, this.status('ONLINE'), { qos: 1 });
    this.log(`Connected to ${this.url} as ${this.id}`);
  }

  async publish(message, kind = 'telemetry', quiet = false) {
    await this.client.publishAsync(`${this.prefix}/${kind}`, JSON.stringify(message), { qos: 1 });
    if (!quiet) this.log(`${kind} ${message.messageId} (${message.timestamp})`);
  }

  async repeat(state) {
    const until = this.duration ? Date.now() + this.duration * 1000 : Infinity;
    while (Date.now() < until) {
      await this.publish(snapshot(this.id, state));
      await this.pause(Math.min(this.interval, Math.max(0, (until - Date.now()) / 1000)));
    }
  }

  /** Cuts the socket without saying goodbye, so the broker sends the will. */
  async vanish() {
    this.client.options.reconnectPeriod = 0;
    this.client.stream.destroy();
    await this.client.endAsync(true);
    this.connected = false;
  }

  async disconnect() {
    // A clean disconnect suppresses the will, so say OFFLINE explicitly.
    await this.client.publishAsync(`${this.prefix}/status`, this.status('OFFLINE'), { qos: 1 });
    await this.client.endAsync();
    this.connected = false;
  }
}
