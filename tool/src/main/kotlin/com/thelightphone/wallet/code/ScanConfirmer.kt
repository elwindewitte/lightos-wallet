package com.thelightphone.wallet.code

/**
 * Decides when a camera read can be trusted. A single blurry or tilted frame can decode
 * to a wrong but valid-looking barcode (seen on real cards: Code 39 `9901315001` read as
 * `990131D001`, and an EAN-13 read as a UPC-A whose check digit happened to fit), so a
 * read only counts once the same value and type come back several times in a row. The
 * caller must space the reads out, or they all see the same bad frame.
 */
class ScanConfirmer {
    private var last: Pair<String, CodeType>? = null
    private var matches = 0

    /** Record one read; true once enough consecutive reads agree on it. */
    fun confirm(value: String, type: CodeType): Boolean {
        val read = value to type
        matches = if (read == last) matches + 1 else 1
        last = read
        return matches >= requiredReads(type)
    }

    private fun requiredReads(type: CodeType): Int = when (type) {
        // Error correction makes a wrong decode practically impossible.
        CodeType.QR -> 1
        // A check digit catches most misreads, but not all.
        CodeType.CODE_128, CodeType.EAN_13, CodeType.EAN_8, CodeType.UPC_A -> 2
        // No mandatory check digit, so nothing else catches a misread.
        CodeType.CODE_39, CodeType.ITF -> 3
    }
}
