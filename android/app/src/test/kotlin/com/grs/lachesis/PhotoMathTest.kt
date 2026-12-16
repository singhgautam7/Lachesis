package com.grs.lachesis

import org.junit.Assert.assertEquals
import org.junit.Test

class PhotoMathTest {
    @Test fun sampleSizeKeepsTheLongEdgeAtOrAboveTarget() {
        assertEquals(2, PhotoCodec.sampleSize(4000, 3000, 1600)) // 2000 >= 1600, 1000 < 1600
        assertEquals(1, PhotoCodec.sampleSize(1600, 900, 1600))
        assertEquals(8, PhotoCodec.sampleSize(4000, 3000, 400))  // 500 >= 400
        assertEquals(1, PhotoCodec.sampleSize(300, 200, 400))
    }

    @Test fun fitScalesTheLongEdgeAndNeverEnlarges() {
        assertEquals(1600 to 1200, PhotoCodec.fit(4000, 3000, 1600))
        assertEquals(1200 to 1600, PhotoCodec.fit(3000, 4000, 1600))
        assertEquals(800 to 600, PhotoCodec.fit(800, 600, 1600))
        assertEquals(400 to 225, PhotoCodec.fit(1600, 900, 400))
    }
}
