package com.sza.tourist.service

/**
 * Path constants for the Wear OS Data Layer - phone side.
 *
 * This product uses its own `/tourist/` prefix (handoff section 5, S0006), disjoint from
 * FastMediaSorter's `/fms/`, so the two products cannot collide on a device where both are installed.
 * Mirrored verbatim in the watch module's `com.sza.tourist.wear.data.wear.WearDataLayerPaths`; a unit
 * test asserts that both files declare the exact same constant map.
 */
object WearDataLayerPaths {

    /**
     * Message, watch -> phone. Starts this phone's distress signal in the mode the watch chose.
     *
     * The payload is the `SosMode` member name and nothing else: the two modules share no source, so the
     * enum's member names are the whole wire contract and an unknown token resolves to `ALL` rather than
     * dropping the command. Under the `/tourist/watch` prefix `phone/src/main/AndroidManifest.xml`
     * declares for `PhoneWearListenerService`, so GMS routes it without an extra filter entry.
     */
    const val SOS_START_FROM_WATCH = "/tourist/watch/sos/start"

    /** Message, watch -> phone. Ends this phone's distress signal, whichever device started it. */
    const val SOS_STOP_FROM_WATCH = "/tourist/watch/sos/stop"

    /**
     * Message, phone -> watch. Starts the watch's distress signal in the mode this phone chose.
     *
     * Under the `/tourist/phone` prefix the watch listener manifest declares.
     */
    const val SOS_START_FROM_PHONE = "/tourist/phone/sos/start"

    /** Message, phone -> watch. Ends the watch's distress signal, whichever device started it. */
    const val SOS_STOP_FROM_PHONE = "/tourist/phone/sos/stop"

    /**
     * Data Item, phone -> watch. Carries the phone's settings the watch mirrors: the unit system
     * (S2731), the only field this product pushes.
     *
     * Under the `/tourist/wear` prefix the watch listener manifest declares. Mirrored verbatim in the
     * watch module's copy of this object.
     */
    const val SETTINGS_PUSH = "/tourist/wear/settings"

    /**
     * Data Item, watch -> phone. Carries the Tourist heart rate and body temperature (S4150).
     *
     * State, not an event: the phone keeps only the latest report and judges its age by arrival time.
     * Sent only while the Tourist screen on the watch already runs the sensors, so the phone never wakes
     * them. Mirrored verbatim in the other module's copy of this object - the two must not drift.
     */
    const val TOURIST_HEALTH = "/tourist/watch/tourist_health"

    /**
     * Data Item, watch -> phone. Asks for the Tourist weather at a rounded watch position (S4152).
     *
     * Sent only while the Tourist screen on the watch is open; its timestamp field makes every request a
     * change, so the phone hears it even at an unchanged position.
     */
    const val TOURIST_WEATHER_REQUEST = "/tourist/watch/tourist_weather_request"

    /**
     * Data Item, phone -> watch. Answers [TOURIST_WEATHER_REQUEST] with the weather details (S4152).
     *
     * State, not an event: Tourist reads the latest answer on opening and judges its age by the
     * observation time inside it.
     */
    const val TOURIST_WEATHER = "/tourist/phone/tourist_weather"

    /**
     * Data Item, phone to watch. The phone's whole Tourist saved-spot set (FMSAND-5665).
     *
     * State, not an event: the set includes deletion marks and is merged by spot id on arrival, so an
     * item that waited out a disconnection still converges. Mirrored verbatim in the watch module.
     */
    const val TOURIST_SPOTS_FROM_PHONE = "/tourist/phone/tourist_spots"

    /**
     * Data Item, watch to phone. The watch's whole Tourist saved-spot set (FMSAND-5665).
     *
     * State, not an event: the set includes deletion marks and is merged by spot id on arrival. Covered
     * by the `/tourist/watch` listener prefix; mirrored verbatim in the watch module.
     */
    const val TOURIST_SPOTS_FROM_WATCH = "/tourist/watch/tourist_spots"

    /**
     * Data Item prefix, watch to phone. One item per saved hike, `<prefix><hike id>` (FMSAND-5666).
     *
     * State, not an event: the item stays until [TOURIST_HIKE_ACK] lists its id, so a hike saved while
     * the phone was away arrives later, and the phone imports by id, so a repeat is harmless. Covered by
     * the `/tourist/watch` listener prefix; mirrored verbatim in the watch module.
     */
    const val TOURIST_HIKE_PREFIX = "/tourist/watch/tourist_hike/"

    /**
     * Data Item, phone to watch. The ids of the watch hikes the phone's log holds (FMSAND-5666).
     *
     * Covered by the `/tourist/phone` listener prefix on the watch; mirrored verbatim in the watch module.
     */
    const val TOURIST_HIKE_ACK = "/tourist/phone/tourist_hike_ack"

    /**
     * Data Item, phone to watch. Carries the phone's Tourist dashboard tile visibility and ordering
     * config (FMSAND-5668).
     *
     * State, not an event: survives disconnection and applies on reconnect. Covered by `/tourist/phone`;
     * mirrored verbatim in the watch module.
     */
    const val TOURIST_TILES_FROM_PHONE = "/tourist/phone/tourist_tiles"

    /**
     * Data Item, phone -> watch. Carries the clock style the phone's Settings picker chose: typeface,
     * seconds and wave palette (S3557, TOURST-0133).
     *
     * State, not an event: the watch keeps only the latest style. Under the `/tourist/wear` prefix the
     * watch listener manifest declares, and its own path so a choice reaches the face without riding the
     * settings exchange. Mirrored verbatim in the other module's copy of this object.
     */
    const val CLOCK_STYLE = "/tourist/wear/clock_style"

    /**
     * Data Item, phone -> watch. Carries the six watch-face button choices (S3558, S4944, TOURST-0133).
     *
     * Its own path for [CLOCK_STYLE]'s reason. Mirrored verbatim in the other module's copy of this object.
     */
    const val FACE_SLOTS = "/tourist/wear/face_slots"

    /**
     * Data Item, phone -> watch. Carries the paired phone's battery report (S3764, S3990, S5265).
     *
     * Under `/tourist/phone` so `WatchWearListenerService` receives it with no manifest edit.
     * Mirrored verbatim in the watch module's copy of this object.
     */
    const val PHONE_BATTERY = "/tourist/phone/phone_battery"

    /**
     * Data Item, watch -> phone. Carries the paired watch's battery runtime snapshot (S5265).
     *
     * Under `/tourist/watch` so `PhoneWearListenerService` receives it with no manifest edit.
     * Mirrored verbatim in the watch module's copy of this object.
     */
    const val WATCH_BATTERY = "/tourist/watch/watch_battery"

    /**
     * Message, watch -> phone. Asks this phone to push a fresh battery report now (S5265).
     *
     * Under `/tourist/watch` so `PhoneWearListenerService` receives it with no manifest edit.
     */
    const val PHONE_BATTERY_REQUEST = "/tourist/watch/phone_battery_request"

    /**
     * Message, phone -> watch. Asks the paired watch to push a fresh battery report now (S5265).
     *
     * Under `/tourist/phone` so `WatchWearListenerService` receives it with no manifest edit.
     */
    const val WATCH_BATTERY_REQUEST = "/tourist/phone/watch_battery_request"

    // --- WearEventEnvelope.eventType constants ---

    /** eventType value for SETTINGS_PUSH envelopes. */
    const val EVENT_SETTINGS = "SETTINGS_PUSH"

    /** eventType value for TOURIST_HEALTH envelopes (S4150). */
    const val EVENT_TOURIST_HEALTH = "TOURIST_HEALTH"

    /** eventType value for TOURIST_WEATHER_REQUEST envelopes (S4152). */
    const val EVENT_TOURIST_WEATHER_REQUEST = "TOURIST_WEATHER_REQUEST"

    /** eventType value for TOURIST_WEATHER envelopes (S4152). */
    const val EVENT_TOURIST_WEATHER = "TOURIST_WEATHER"

    /** eventType value for TOURIST_SPOTS_FROM_PHONE and TOURIST_SPOTS_FROM_WATCH envelopes (FMSAND-5665). */
    const val EVENT_TOURIST_SPOTS = "TOURIST_SPOTS"

    /** eventType value for TOURIST_HIKE_PREFIX envelopes (FMSAND-5666). */
    const val EVENT_TOURIST_HIKE = "TOURIST_HIKE"

    /** eventType value for TOURIST_HIKE_ACK envelopes (FMSAND-5666). */
    const val EVENT_TOURIST_HIKE_ACK = "TOURIST_HIKE_ACK"

    /** eventType value for TOURIST_TILES_FROM_PHONE envelopes (FMSAND-5668). */
    const val EVENT_TOURIST_TILES = "TOURIST_TILES"

    /** eventType value for CLOCK_STYLE envelopes (S3557). */
    const val EVENT_CLOCK_STYLE = "CLOCK_STYLE"

    /** eventType value for FACE_SLOTS envelopes (S3558). */
    const val EVENT_FACE_SLOTS = "FACE_SLOTS"

    /** eventType value for PHONE_BATTERY envelopes (S3764, S3990, S5265). */
    const val EVENT_PHONE_BATTERY = "PHONE_BATTERY"

    /** eventType value for WATCH_BATTERY envelopes (S5265). */
    const val EVENT_WATCH_BATTERY = "WATCH_BATTERY"
}
