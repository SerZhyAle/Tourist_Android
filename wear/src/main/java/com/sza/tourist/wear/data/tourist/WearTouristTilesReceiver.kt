package com.sza.tourist.wear.data.tourist

import com.google.gson.Gson
import com.google.gson.JsonParseException
import com.sza.tourist.wear.domain.model.WearEventEnvelopeCodec
import com.sza.tourist.wear.domain.model.WearTouristTilesPayload
import com.sza.tourist.wear.domain.repository.WearTouristTileConfigRepository
import timber.log.Timber
import javax.inject.Inject

/**
 * FMSAND-5668: applies the phone's Tourist tile configuration onto the watch.
 *
 * In Tourist (S0064), both `store` and `noLegal` editions ship the watch dashboard unconditionally.
 */
class WearTouristTilesReceiver @Inject constructor(
    private val gson: Gson,
    private val tileConfigRepository: WearTouristTileConfigRepository,
) {
    private val envelopeCodec = WearEventEnvelopeCodec()

    suspend fun handle(data: ByteArray) {
        val payload = decode(data) ?: return
        tileConfigRepository.applyPhoneSync(payload)
    }

    private fun decode(data: ByteArray): WearTouristTilesPayload? = try {
        val envelope = envelopeCodec.decode(data)
        gson.fromJson(envelope.data.decodeToString(), WearTouristTilesPayload::class.java)
    } catch (e: JsonParseException) {
        Timber.w(e, "Phone Tourist tile config not decodable - dropped")
        null
    } catch (e: IllegalArgumentException) {
        Timber.w(e, "Phone Tourist tile config envelope malformed - dropped")
        null
    } catch (e: IllegalStateException) {
        Timber.w(e, "Phone Tourist tile config envelope is not an object - dropped")
        null
    }
}
