import pytest

from cv_engine.pipeline import EXPERIMENT_MODES, SESSION_DEFAULTS, validated_session


def test_circular_motion_and_rotation_are_modes():
    assert {"circular_motion", "rotation"} <= set(EXPERIMENT_MODES)


def test_rolling_shape_is_checked():
    session = validated_session(SESSION_DEFAULTS, {"mode": "rotation", "rolling_shape": "hoop"})
    assert session["rolling_shape"] == "hoop"
    with pytest.raises(ValueError):
        validated_session(SESSION_DEFAULTS, {"mode": "rotation", "rolling_shape": "cube"})
