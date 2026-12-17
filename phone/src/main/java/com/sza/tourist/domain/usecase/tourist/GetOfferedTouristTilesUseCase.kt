package com.sza.tourist.domain.usecase.tourist

import com.sza.tourist.core.capability.WatchHealthCapability
import com.sza.tourist.domain.model.sensors.SensorCapability
import com.sza.tourist.domain.model.tourist.TouristTileType
import com.sza.tourist.domain.model.tourist.isOfferedFor
import com.sza.tourist.domain.repository.SensorAvailabilityRepository
import javax.inject.Inject

/**
 * FMSAND-5668: the Tourist tiles this device can show at all - its sensors and the watch health link decide,
 * never a permission, so the tile editor lists only what could ever fill.
 */
class GetOfferedTouristTilesUseCase @Inject constructor(
    private val sensorAvailabilityRepository: SensorAvailabilityRepository,
    private val watchHealthCapability: WatchHealthCapability,
) {
    operator fun invoke(): List<TouristTileType> {
        val capabilities = SensorCapability.entries
            .filter { sensorAvailabilityRepository.isAvailable(it) }
            .toSet()
        val watchOffered = watchHealthCapability.isOffered
        return TouristTileType.entries.filter { it.isOfferedFor(capabilities, watchOffered) }
    }
}
