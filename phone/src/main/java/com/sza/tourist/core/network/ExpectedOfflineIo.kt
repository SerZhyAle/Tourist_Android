package com.sza.tourist.core.network

import java.net.SocketException
import java.net.SocketTimeoutException
import java.net.UnknownHostException
import javax.net.ssl.SSLException

/**
 * Whether [this] (or a cause in its chain) is an expected offline/unreachable transport failure
 * whose stacktrace adds no diagnostic value over its class name and message.
 * Covers [UnknownHostException], [SocketTimeoutException], and [SocketException] (including
 * ConnectException and NoRouteToHostException), while returning false on [SSLException].
 */
fun Throwable?.isExpectedOfflineIo(): Boolean {
    val chain = generateSequence(this) { it.cause }.take(OFFLINE_CAUSE_MAX_DEPTH).toList()
    return chain.none { it is SSLException } &&
        chain.any { it is UnknownHostException || it is SocketTimeoutException || it is SocketException }
}

private const val OFFLINE_CAUSE_MAX_DEPTH = 8
