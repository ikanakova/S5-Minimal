// Fixed metrics of the Saira bitmap fonts in resources/fonts, measured from the glyph atlases.
// Saira fonts: copyright 2016 The Saira Project Authors, SIL Open Font License 1.1 (see licenses/).
// Visible = pixels with at least 50% coverage. x is relative to the pen origin of one glyph and y to the
// top of the font line box, i.e. relative to the x/y passed to drawText() with TEXT_JUSTIFY_LEFT.
// Right/bottom values are exclusive. The font generator (agent tooling) never writes this file; it verifies
// these constants against the regenerated fonts and refuses to write fonts when they differ.
module FontData {
    // Time: tabular digits in a fixed cell; the ink bounds are the union over the digits 0-9.
    const TIME_CELL = 35;
    const TIME_COLON_ADV = 15;
    const TIME_INK_LEFT = 3;
    const TIME_INK_RIGHT = 32;
    // Flat (non-overshooting) digit top and height; the baseline is TIME_FLAT_TOP + TIME_FLAT_H.
    const TIME_FLAT_TOP = 1;
    const TIME_FLAT_H = 60;

    // Day number: tabular digits whose ink is inset in the cell; "1" is narrower than the others.
    const DAY_CELL = 23;
    const DAY_INK_INSET = 3;
    const DAY_ONE_INK_INSET = 8;
    const DAY_FLAT_TOP = 1;
    const DAY_FLAT_H = 40;

    // Seconds and field value: tabular digits; all digits share the vertical ink 1..31.
    const SMALL_CELL = 17;
    const SMALL_INK_LEFT = 1;
    const SMALL_INK_RIGHT = 16;
    const SMALL_FLAT_TOP = 1;
    const SMALL_FLAT_H = 30;

    // Labels: cap top, cap height and baseline of flat capitals (accents and descenders extend beyond).
    const LABEL_CAP_TOP = 4;
    const LABEL_CAP_H = 13;
    const LABEL_BASE = 17;
}
