package com.sza.tourist.wear.domain.capability

/**
 * FMSAND-5669 / TOURST-0190: whether this build offers the Tourist program.
 *
 * Adapted for Tourist for Android (local-by-design): both `store` and `noLegal` ship the Tourist
 * dashboard (`offersHealthFeatures`, no `offersDeviceDiagnostics` split). One answer for the launch
 * resolver and the hiking face slots, so the two cannot disagree.
 */
fun WearRestrictedCapabilities.offersTouristProgram(): Boolean = offersHealthFeatures
