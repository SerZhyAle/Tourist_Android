package com.sza.tourist.core.capability

import javax.inject.Inject

/**
 * The `store` edition's answer: the watch tiles are not offered. The store watch carries the Tourist
 * dashboard without its body-sensor readings (owner, 2026-11-14, S0064, narrowing decision 4.3 of S0008):
 * it reads no heart rate and no body temperature and publishes no health report, so the two tiles - the
 * watch's heart rate and body temperature - explain themselves in the grid instead of showing a value.
 */
class StoreWatchHealthCapability @Inject constructor() : WatchHealthCapability {
    override val isOffered: Boolean = false
}
