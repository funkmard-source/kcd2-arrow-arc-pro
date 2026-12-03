-- arrow_arc v2.7.2 default configuration
-- Angular pixel scaling works uniformly across 1080p, 1440p, 4K, and ultrawide displays

ArrowArc.cfg = {
    enabled             = true,
    trajectory          = true,
    impactMark          = true,
    distanceLabel       = true,
    noSway              = true,
    targetHighlight     = true,
    previewWhileDrawing = true,
    boldLines           = true,
    lineStyle           = "solid",
    markScale           = 1.00,

    lineColor           = { 0.3020, 0.8784, 1.0000 },
    markColor           = { 1.0000, 0.9412, 0.0784 },
    targetColor         = { 1.0000, 0.2196, 0.1608 },

    crosshair = {
        outlineShow     = false,
        outlineAlpha    = 0.70,

        dotShow         = false,
        dotSize         = 2.00,
        dotAlpha        = 1.00,

        innerShow       = true,
        innerLength     = 4.50,
        innerThickness  = 2,
        innerOffset     = 0.00,
        innerAlpha      = 1.00,

        outerShow       = false,
        outerLength     = 3.00,
        outerThickness  = 1,
        outerOffset     = 8.00,
        outerAlpha      = 0.55,
    },

    masterFletcher      = nil,
}
