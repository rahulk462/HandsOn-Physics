"""Circular motion and the rolling race (rotation mode)."""

from __future__ import annotations

import unittest
from math import cos, pi, radians, sin

from physics_engine import PhysicsSession, Vector2D, motion_model
from physics_engine.kinematics import fit_circle


def _forces(result: dict) -> dict:
    return {item["name"]: item for item in result["forces"]}


class FitCircleTests(unittest.TestCase):
    def test_quarter_turn_finds_centre_and_radius(self) -> None:
        points = [(0.3 + 0.2 * cos(a), 0.1 + 0.2 * sin(a)) for a in (i * pi / 40 for i in range(21))]
        center, radius = fit_circle(points)
        self.assertAlmostEqual(center.x, 0.3, places=6)
        self.assertAlmostEqual(center.y, 0.1, places=6)
        self.assertAlmostEqual(radius, 0.2, places=6)

    def test_short_arc_is_not_enough(self) -> None:
        points = [(0.2 * cos(a), 0.2 * sin(a)) for a in (i * pi / 200 for i in range(21))]
        self.assertIsNone(fit_circle(points))

    def test_straight_line_is_rejected(self) -> None:
        self.assertIsNone(fit_circle([(0.01 * i, 0.02 * i) for i in range(20)]))


class CircularMotionModelTests(unittest.TestCase):
    def test_friction_supplies_mv2_over_r_toward_centre(self) -> None:
        # 0.2 m from the centre, moving at 0.6 m/s: a_c = 1.8 m/s^2.
        result = motion_model(
            "circular_motion", Vector2D(0.2, 0.0), Vector2D(0.0, 0.6), Vector2D(-1.7, 0.0), 0.05,
            {"circle_center_m": {"x": 0.0, "y": 0.0}},
        )
        forces = _forces(result)
        self.assertNotIn("gravity", forces)
        self.assertAlmostEqual(forces["friction"]["x"], -0.05 * 1.8)
        self.assertAlmostEqual(forces["friction"]["y"], 0.0)
        self.assertAlmostEqual(forces["net"]["x"], -0.05 * 1.7)
        extras = result["extras"]
        self.assertAlmostEqual(extras["radius_m"], 0.2)
        self.assertAlmostEqual(extras["omega_rad_s"], 3.0)
        self.assertAlmostEqual(extras["period_s"], 2 * pi / 3.0)
        self.assertAlmostEqual(extras["centripetal_model_mps2"], 1.8)
        self.assertAlmostEqual(extras["centripetal_measured_mps2"], 1.7)
        self.assertNotIn("potential", result["energy"])

    def test_no_centre_yet_means_no_model_force(self) -> None:
        result = motion_model("circular_motion", Vector2D(0.2, 0.0), Vector2D(0.0, 0.6), None, 0.05, {})
        self.assertEqual(result["forces"], [])
        self.assertEqual(result["extras"], {})


class RotationModelTests(unittest.TestCase):
    def test_rolling_disk_reports_its_spin_energy_and_inertia(self) -> None:
        angle = 20.0
        g_along = 9.81 * sin(radians(angle))
        a = g_along / 1.5  # a solid cylinder
        # A ramp falling toward +x (negative angle), moving down it.
        down = Vector2D(cos(radians(angle)), -sin(radians(angle)))
        result = motion_model(
            "rotation", Vector2D(0.1, 0.2), Vector2D(down.x, down.y),
            Vector2D(a * down.x, a * down.y), 0.2,
            {"ramp_angle_deg": -angle, "rolling_shape": "cylinder"},
        )
        extras = result["extras"]
        self.assertAlmostEqual(extras["inertia_factor"], 0.5)
        self.assertAlmostEqual(extras["inertia_factor_measured"], 0.5)
        self.assertAlmostEqual(result["energy"]["kinetic"], 0.1)
        self.assertAlmostEqual(result["energy"]["rotational"], 0.05)
        # Static friction points up the slope and is a third of mg sin(angle).
        friction = _forces(result)["friction"]
        along = friction["x"] * down.x + friction["y"] * down.y
        self.assertAlmostEqual(along, -0.2 * g_along / 3)
        self.assertNotIn("mu", extras)

    def test_hoop_rolled_uphill_still_measures_its_inertia(self) -> None:
        angle = 15.0
        a = 9.81 * sin(radians(angle)) / 2.0
        up = Vector2D(cos(radians(angle)), sin(radians(angle)))
        # Ramp rising toward +x, ball moving up it and slowing.
        result = motion_model(
            "rotation", Vector2D(0.0, 0.0), Vector2D(0.5 * up.x, 0.5 * up.y),
            Vector2D(-a * up.x, -a * up.y), 0.1, {"ramp_angle_deg": angle, "rolling_shape": "hoop"},
        )
        self.assertAlmostEqual(result["extras"]["inertia_factor_measured"], 1.0)
        self.assertAlmostEqual(result["energy"]["rotational"], result["energy"]["kinetic"])

    def test_default_shape_is_a_cylinder(self) -> None:
        result = motion_model("rotation", Vector2D(0, 0), Vector2D(0.3, 0), None, 0.1, {})
        self.assertAlmostEqual(result["extras"]["inertia_factor"], 0.5)


class CircularSessionTests(unittest.TestCase):
    def test_turntable_centre_is_found_and_reported(self) -> None:
        session = PhysicsSession()
        settings = {"mode": "circular_motion", "mass_kg": 0.05}
        omega, radius = 3.5, 0.15
        result = None
        for index in range(60):
            t = index / 30
            obj = {
                "id": 3, "target": True, "score": 0.99,
                "pixel": {"x": 100, "y": 100}, "bbox": {"x": 90, "y": 90, "w": 20, "h": 20},
                "position": {"x": 0.4 + radius * cos(omega * t), "y": 0.3 + radius * sin(omega * t)},
                "width_m": 0.03,
            }
            result = session.process_frame(
                {"type": "frame", "frame_id": index, "timestamp": t, "tracked": True,
                 "objects": [obj], "target_id": 3},
                settings,
            )
        extras = result["extras"]
        self.assertAlmostEqual(extras["radius_m"], radius, places=3)
        self.assertAlmostEqual(extras["omega_rad_s"], omega, delta=0.05)
        self.assertAlmostEqual(extras["centripetal_model_mps2"], omega**2 * radius, delta=0.05)
        # Measured and model accelerations agree within a few percent.
        self.assertAlmostEqual(extras["centripetal_measured_mps2"], omega**2 * radius, delta=0.05 * omega**2 * radius)
        self.assertNotIn("contacts", result)
        self.assertIn("friction", _forces(result))


if __name__ == "__main__":
    unittest.main()
