/* SPDX-License-Identifier: BSD-2-Clause */
/*
 * Copyright (C) 2026, DroneLeaf
 *
 * camera helper for Arducam Pivariety modules (kernel driver arducam-pivariety)
 *
 * A Pivariety module puts Arducam's controller between the host and the image
 * sensor: the sensor never answers on I2C itself, and the controller presents
 * one generic V4L2 sub-device whatever sensor is behind it. Its controls are
 * sensor-independent:
 *
 *   analogue gain   in 1/100 steps (100 = 1.0x)
 *   exposure        in lines
 *   hblank / vblank in pixels / lines
 *
 * Arducam's own libcamera fork reads the tuning data and the control delays
 * from the module through its closed arducam_pivariety library. This helper
 * does not: the tuning file is arducam-pivariety.json (shipped as the IMX462
 * tuning, the module this was qualified with on racer-120; point
 * LIBCAMERA_RPI_TUNING_FILE at another sensor's file for another module), and
 * the delays and hidden frames are the values the IMX462 module reports
 * (camera_sensor_properties.cpp, hideFramesModeSwitch), written here as
 * constants. The tuning's exposure modes go to 200x gain, the controller's
 * maximum, as in the module's own tuning.
 */

#include <algorithm>
#include <cmath>

#include "cam_helper.h"

namespace {

using namespace RPiController;

class CamHelperArducamPivariety : public CamHelper
{
public:
	CamHelperArducamPivariety();
	uint32_t gainCode(double gain) const override;
	double gain(uint32_t gainCode) const override;
	unsigned int hideFramesModeSwitch() const override;
	unsigned int mistrustMetadataStartup() const override;
	unsigned int mistrustMetadataModeSwitch() const override;

private:
	/*
	 * Smallest difference between the frame length and integration time,
	 * in units of lines.
	 */
	static constexpr unsigned int kFrameIntegrationDiff = 4;
	/* The controller's gain control counts hundredths. */
	static constexpr double kGainCodePerUnit = 100.0;
};

/* The module sends no embedded data: no metadata parser. */
CamHelperArducamPivariety::CamHelperArducamPivariety()
	: CamHelper({}, kFrameIntegrationDiff)
{
}

uint32_t CamHelperArducamPivariety::gainCode(double gain) const
{
	return static_cast<uint32_t>(std::lround(std::max(gain, 1.0) * kGainCodePerUnit));
}

double CamHelperArducamPivariety::gain(uint32_t gainCode) const
{
	return static_cast<double>(gainCode) / kGainCodePerUnit;
}

unsigned int CamHelperArducamPivariety::hideFramesModeSwitch() const
{
	/*
	 * After a mode switch the first frames are under-exposed: the IMX462
	 * module reports 4 (firmware 1.4, read with Arducam's SDK).
	 */
	return 4;
}

unsigned int CamHelperArducamPivariety::mistrustMetadataStartup() const
{
	/* The first frames are under-exposed: no good for the control algorithms. */
	return 2;
}

unsigned int CamHelperArducamPivariety::mistrustMetadataModeSwitch() const
{
	return 2;
}

CamHelper *create()
{
	return new CamHelperArducamPivariety();
}

RegisterCamHelper reg("arducam-pivariety", &create);

} /* namespace */
