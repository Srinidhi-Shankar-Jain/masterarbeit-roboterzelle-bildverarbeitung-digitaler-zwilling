"""Camera-pixel to robot-XY mapping documented for the thesis setup.

The coefficients below are the final 10-point affine fit recorded for the
registered red TCP/reference point. They are installation-specific and
should be recalibrated for a different camera/robot geometry.
"""

def camera_to_robot_xy(u: float, v: float) -> tuple[float, float]:
    robot_x = 0.0602032109 * u + 1.75835554 * v - 121.398556
    robot_y = 1.83433394 * u + 0.0190422562 * v - 1095.88901
    return robot_x, robot_y


if __name__ == "__main__":
    # Example using one recorded calibration observation.
    print(camera_to_robot_xy(376, 245))
