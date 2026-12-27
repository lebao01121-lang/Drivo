const apiBaseUrl = process.env.API_BASE_URL ?? 'http://localhost:3001/v1';
const deviceCount = Number(process.env.SIM_DEVICE_COUNT ?? 10);

async function runSimulator() {
  console.log(`Drivo GPS 4G Device Simulator -> ${apiBaseUrl}/iot/telemetry (${deviceCount} devices)`);
  for (let i = 1; i <= deviceCount; i++) {
    const isAnomaly = i === deviceCount;
    const packet = {
      deviceId: `gps-sim-${String(i).padStart(4, '0')}`,
      vehicleId: i % 2 === 0 ? 'veh-han-001' : 'veh-hcm-001',
      bookingId: null,
      latitude: i % 2 === 0 ? 21.0285 + i * 0.0002 : 10.7769 + i * 0.0002,
      longitude: i % 2 === 0 ? 105.8542 : 106.7009,
      speedKmh: isAnomaly ? 85 : 32,
      accOn: true,
      batteryPercent: isAnomaly ? 11 : 88,
      signalLostMinutes: isAnomaly ? 50 : 0,
      tamperDetected: isAnomaly,
      outsideBorderGeofence: isAnomaly,
      overdueHours: isAnomaly ? 7 : 0,
      timestamp: new Date().toISOString(),
    };
    const res = await fetch(`${apiBaseUrl}/iot/telemetry`, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify(packet),
    });
    const body = await res.json();
    console.log(`[${packet.deviceId}] HTTP ${res.status} -> level=${body.level}, score=${body.riskScore}`);
  }
}

runSimulator().catch((err) => {
  console.error('GPS simulator failed (ensure backend dev server is running):', err.message);
  process.exit(1);
});
