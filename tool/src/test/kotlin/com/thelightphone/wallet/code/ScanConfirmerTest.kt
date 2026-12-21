package com.thelightphone.wallet.code

import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue

class ScanConfirmerTest {
    private val confirmer = ScanConfirmer()

    @Test fun qrIsTrustedImmediately() =
        assertTrue(confirmer.confirm("2742004106927", CodeType.QR))

    // Real misread of an Albert Heijn card: wrong value, wrong type, valid check digit.
    @Test fun checksummedMisreadIsDiscarded() {
        assertFalse(confirmer.confirm("624090989726", CodeType.UPC_A))
        assertFalse(confirmer.confirm("2620694989726", CodeType.EAN_13))
        assertTrue(confirmer.confirm("2620694989726", CodeType.EAN_13))
    }

    // Real misread of a Bouwmaat card: Code 39 has no check digit.
    @Test fun code39MisreadRestartsTheCount() {
        assertFalse(confirmer.confirm("9901315001", CodeType.CODE_39))
        assertFalse(confirmer.confirm("9901315001", CodeType.CODE_39))
        assertFalse(confirmer.confirm("990131D001", CodeType.CODE_39))
        assertFalse(confirmer.confirm("9901315001", CodeType.CODE_39))
        assertFalse(confirmer.confirm("9901315001", CodeType.CODE_39))
        assertTrue(confirmer.confirm("9901315001", CodeType.CODE_39))
    }

    @Test fun sameValueAsAnotherTypeDoesNotCount() {
        assertFalse(confirmer.confirm("12345678", CodeType.CODE_128))
        assertFalse(confirmer.confirm("12345678", CodeType.ITF))
    }
}
