class_name AerodynamicDrag
extends RefCounted

## Input is velocity relative to air in BODY axes, not world velocity.
static func force_body(relative_velocity_m_s: Vector3, density_kg_m3: float, cd_area_m2: Vector3) -> Vector3:
	if not relative_velocity_m_s.is_finite() or not is_finite(density_kg_m3) or density_kg_m3 < 0.0 or not cd_area_m2.is_finite():
		return Vector3.ZERO
	if cd_area_m2.x < 0.0 or cd_area_m2.y < 0.0 or cd_area_m2.z < 0.0:
		return Vector3.ZERO
	var force := Vector3.ZERO
	for axis in 3:
		force[axis] = -0.5 * density_kg_m3 * cd_area_m2[axis] * absf(relative_velocity_m_s[axis]) * relative_velocity_m_s[axis]
	return force if force.is_finite() else Vector3.ZERO

static func torque_body(angular_velocity_rad_s: Vector3, coefficients_nm_s: Vector3) -> Vector3:
	if not angular_velocity_rad_s.is_finite() or not coefficients_nm_s.is_finite() or coefficients_nm_s.x < 0.0 or coefficients_nm_s.y < 0.0 or coefficients_nm_s.z < 0.0:
		return Vector3.ZERO
	var torque := -angular_velocity_rad_s * coefficients_nm_s
	return torque if torque.is_finite() else Vector3.ZERO
