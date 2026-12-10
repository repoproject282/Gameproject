"""Unit tests for the real-game telemetry package acceptance checks."""

import csv
import tempfile
import unittest
from pathlib import Path

from capture_review import REQUIRED_COLUMNS, validate_telemetry


class CaptureTelemetryTests(unittest.TestCase):
    def write_csv(self, rows, fields=None):
        temporary = tempfile.NamedTemporaryFile(mode="w", newline="", encoding="utf-8", suffix=".csv", delete=False)
        self.addCleanup(lambda: Path(temporary.name).unlink(missing_ok=True))
        fieldnames = fields or sorted(REQUIRED_COLUMNS)
        writer = csv.DictWriter(temporary, fieldnames=fieldnames, extrasaction="ignore")
        writer.writeheader()
        writer.writerows(rows)
        temporary.close()
        return Path(temporary.name)

    @staticmethod
    def sample(timestamp, frame, hero="true", camera="true", state="Cruise"):
        row = {key: "0" for key in REQUIRED_COLUMNS}
        row.update({
            "monotonic_seconds": str(timestamp), "frame_counter": str(frame),
            "delta_seconds": "0.016", "hero_valid": hero,
            "camera_valid": camera, "flight_state": state,
            "combat_state": "N/A", "hero_speed_mps": "42.5",
            "dive_energy": "0.25", "boost_meter": "0.8",
        })
        return row

    def test_accepts_live_hero_camera_and_flight_samples(self):
        path = self.write_csv([self.sample(1.0, 10), self.sample(1.016, 11, state="Boost")])
        count, first, last = validate_telemetry(path)
        self.assertEqual(count, 2)
        self.assertAlmostEqual(first, 1.0)
        self.assertAlmostEqual(last, 1.016)

    def test_rejects_missing_flight_telemetry_columns(self):
        fields = sorted(REQUIRED_COLUMNS - {"flight_state"})
        path = self.write_csv([self.sample(1.0, 10), self.sample(1.016, 11)], fields)
        with self.assertRaisesRegex(RuntimeError, "flight_state"):
            validate_telemetry(path)

    def test_rejects_non_monotonic_frame_counter(self):
        path = self.write_csv([self.sample(1.0, 10), self.sample(1.016, 10)])
        with self.assertRaisesRegex(RuntimeError, "Frame counter"):
            validate_telemetry(path)

    def test_rejects_capture_without_a_hero_sample(self):
        path = self.write_csv([
            self.sample(1.0, 10, hero="false", state="N/A"),
            self.sample(1.016, 11, hero="false", state="N/A"),
        ])
        with self.assertRaisesRegex(RuntimeError, "tagged hero pawn"):
            validate_telemetry(path)


if __name__ == "__main__":
    unittest.main()
