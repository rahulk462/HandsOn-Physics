"""Momentum mode (two carts with their own masses) and energy mode (cart on a ramp)."""

import unittest

from physics_engine import PhysicsSession
from physics_engine.models import GRAVITY_MPS2
from physics_engine.session import EnergyRun

FPS = 30.0


def cart(obj_id: int, x: float, target: bool, y: float = 0.05) -> dict:
    return {
        "id": obj_id, "target": target, "score": 0.99,
        "pixel": {"x": 1000 * x, "y": 300}, "bbox": {"x": 1000 * x - 20, "y": 280, "w": 40, "h": 40},
        "position": {"x": x, "y": y}, "width_m": 0.08,
    }


def frame(index: int, objects: list[dict]) -> dict:
    return {"type": "frame", "frame_id": index, "timestamp": index / FPS, "tracked": True, "objects": objects}


def run_collision(m1: float, m2: float, u1: float, v1: float, v2: float) -> dict:
    """Cart 1 (the target, deliberately the higher ID) rolls at u1 into cart 2 at rest.
    After contact at t = 1 s they move at v1 and v2. Returns the last state."""
    session = PhysicsSession()
    settings = {"mode": "momentum", "mass_kg": 0.1, "collision_masses_kg": [m1, m2]}
    hit = 1.0
    x1_hit, x2_rest = 0.5, 0.58  # touching: 0.08 m apart, centre to centre
    state = {}
    for index in range(int(2.2 * FPS)):
        t = index / FPS
        if t < hit:
            x1, x2 = x1_hit - u1 * (hit - t), x2_rest
        else:
            x1, x2 = x1_hit + v1 * (t - hit), x2_rest + v2 * (t - hit)
        state = session.process_frame(frame(index, [cart(3, x2, False), cart(9, x1, True)]), settings)
    return state


class MomentumModeTests(unittest.TestCase):
    def test_perfectly_inelastic_unequal_masses(self) -> None:
        # 0.3 kg at 0.6 m/s sticks to 0.1 kg: together at 0.45 m/s.
        extras = run_collision(0.3, 0.1, 0.6, 0.45, 0.45)["extras"]

        self.assertAlmostEqual(extras["momentum_before"], 0.18, delta=0.01)
        self.assertAlmostEqual(extras["momentum_after"], 0.18, delta=0.01)
        self.assertAlmostEqual(extras["restitution"], 0.0, delta=0.05)
        self.assertAlmostEqual(extras["kinetic_retained"], 0.75, delta=0.03)

    def test_elastic_unequal_masses(self) -> None:
        # 0.1 kg at 0.6 m/s into 0.2 kg: bounces back at 0.2, partner leaves at 0.4.
        extras = run_collision(0.1, 0.2, 0.6, -0.2, 0.4)["extras"]

        self.assertAlmostEqual(extras["momentum_before"], 0.06, delta=0.005)
        self.assertAlmostEqual(extras["momentum_after"], 0.06, delta=0.005)
        self.assertAlmostEqual(extras["restitution"], 1.0, delta=0.05)
        self.assertAlmostEqual(extras["kinetic_retained"], 1.0, delta=0.05)

    def test_live_momentum_uses_each_objects_own_mass(self) -> None:
        extras = run_collision(0.1, 0.2, 0.6, -0.2, 0.4)["extras"]

        self.assertAlmostEqual(extras["momentum_1_x"], 0.1 * -0.2, delta=0.003)
        self.assertAlmostEqual(extras["momentum_2_x"], 0.2 * 0.4, delta=0.003)
        self.assertAlmostEqual(extras["momentum_total_x"], 0.06, delta=0.005)
        # The target's own readout uses its own mass too.
        self.assertAlmostEqual(extras["momentum_x"], 0.1 * -0.2, delta=0.003)


class EnergyRunTests(unittest.TestCase):
    def test_bars_add_up_to_the_starting_energy(self) -> None:
        run = EnergyRun()
        m = 0.5
        # First, the bottom of the ramp is seen (the cart starts there), then the
        # cart is placed at the top and released.
        run.update(m, 0.0, 0.0)
        run.update(m, 0.2, 0.0)
        energy, extras = run.update(m, 0.1, 1.0)  # halfway down, moving

        start = m * GRAVITY_MPS2 * 0.2
        self.assertAlmostEqual(extras["energy_start"], start)
        self.assertAlmostEqual(energy["potential"], m * GRAVITY_MPS2 * 0.1)
        self.assertAlmostEqual(energy["kinetic"], 0.25)
        self.assertAlmostEqual(energy["kinetic"] + energy["potential"] + energy["thermal"], start)
        self.assertAlmostEqual(extras["energy_lost"], start - 0.25 - m * GRAVITY_MPS2 * 0.1)
        self.assertAlmostEqual(extras["speed_no_loss"], (2 * GRAVITY_MPS2 * 0.1) ** 0.5)

    def test_result_stays_after_the_cart_stops(self) -> None:
        run = EnergyRun()
        run.update(0.5, 0.2, 0.0)
        run.update(0.5, 0.1, 1.0)
        energy, extras = run.update(0.5, 0.0, 0.0)  # stopped at the bottom

        self.assertAlmostEqual(extras["energy_lost"], 0.5 * GRAVITY_MPS2 * 0.2)
        self.assertAlmostEqual(extras["energy_lost_fraction"], 1.0)
        self.assertEqual(energy["kinetic"], 0.0)

    def test_lifting_the_cart_is_not_a_loss(self) -> None:
        run = EnergyRun()
        run.update(0.5, 0.0, 0.0)
        _, extras = run.update(0.5, 0.15, 0.4)  # carried up by hand

        self.assertEqual(extras["energy_lost"], 0.0)


class EnergyModeTests(unittest.TestCase):
    def test_cart_rolling_down_a_ramp_with_friction(self) -> None:
        # 20 degree ramp, a = 2.0 m/s^2 along it (g sin 20 is 3.36, so friction takes
        # some). The ramp's bottom was seen first, at y = 0.
        session = PhysicsSession()
        settings = {"mode": "energy", "mass_kg": 0.5}
        sin20, cos20 = 0.34202, 0.93969
        top, a = 0.3, 2.0
        index = 0
        state = {}
        for _ in range(10):  # resting at the bottom of the ramp
            state = session.process_frame(frame(index, [cart(1, 0.8, True, y=0.0)]), settings)
            index += 1
        for _ in range(10):  # placed at the top (tracking restarts after the jump)
            state = session.process_frame(frame(index, [cart(1, 0.0, True, y=top)]), settings)
            index += 1
        release = index / FPS
        while True:
            t = index / FPS - release
            s = 0.5 * a * t * t
            if s * sin20 > top - 0.05:
                break
            state = session.process_frame(frame(index, [cart(1, s * cos20, True, y=top - s * sin20)]), settings)
            index += 1

        energy, extras = state["energy"], state["extras"]
        start = 0.5 * GRAVITY_MPS2 * top
        self.assertAlmostEqual(extras["energy_start"], start, delta=0.01)
        self.assertAlmostEqual(energy["kinetic"] + energy["potential"] + energy["thermal"], start, delta=0.01)
        # Friction's share of the drop so far is 1 - a / (g sin 20).
        dropped = start - energy["potential"]
        self.assertAlmostEqual(energy["thermal"] / dropped, 1 - a / (GRAVITY_MPS2 * sin20), delta=0.05)
        self.assertAlmostEqual(extras["angle_deg"], -20, delta=1)


if __name__ == "__main__":
    unittest.main()
