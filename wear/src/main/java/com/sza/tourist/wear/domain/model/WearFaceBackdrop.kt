package com.sza.tourist.wear.domain.model

/**
 * S3707: what the watch face draws behind its dial, derived from the watch app's own backdrop so the
 * two match one to one.
 *
 * [ordinal] is the digit the face encoder packs and the face scene decodes, so the order is frozen.
 * S3708: [PHOTO] only hides the face's waves and particles. Tourist never delivers a photo backdrop to the
 * watch (TOURST-0133 keeps the photo slots out of scope), so nothing here produces it; the digit stays
 * reserved because the face scene still decodes four backdrop values.
 */
enum class WearFaceBackdrop {
    ANIMATION,
    STILL,
    NONE,
    PHOTO;

    companion object {
        /** Disabled animations freeze the app's backdrop through the reduced power policy; the face follows. */
        fun of(background: WearBackground, animationsDisabled: Boolean): WearFaceBackdrop = when (background) {
            is WearBackground.None -> NONE
            is WearBackground.BrandedStill -> STILL
            is WearBackground.BrandedAnimation -> if (animationsDisabled) STILL else ANIMATION
            // The app draws a delivered frame still whether or not animations are disabled.
            is WearBackground.Image -> PHOTO
        }
    }
}
