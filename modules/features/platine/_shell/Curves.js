.pragma library
// The shell's one motion curve: a critically damped spring (damping ratio 1, mass 1), the same
// physics niri uses for its own animations. Its shape never changes; the stiffness only sets how
// long it takes to settle (within 0.1 %): stiff for small things, softer for big ones.
// Exceptions keep their own rhythm on purpose: the lock (equaliser), the prompt (instant), the
// session screen (fader notches), the small bounce of direct reactions to the hand.

const K = 9.23; // omega * t at which the spring is within 0.1 % of its target

function springMs(stiffness) {
    return Math.round(1000 * K / Math.sqrt(stiffness));
}

// Position over normalised time 0..1 (rescaled to land exactly on 1).
function spring(t) {
    if (t <= 0)
        return 0;
    if (t >= 1)
        return 1;
    return (1 - (1 + K * t) * Math.exp(-K * t)) / (1 - (1 + K) * Math.exp(-K));
}

// The same curve as a Bézier for QML's Easing.Bezier (within 2 % of it), arriving and leaving.
var springCurve = [0.29, 0.50, 0.04, 1.00, 1, 1];
// Stiffness by size: a full-width sheet, a card, a row; leaving is stiffer (quicker).
var sheetStiffness = 400;
var cardStiffness = 700;
var rowStiffness = 900;
var leaveStiffness = 800;
var sheetMs = springMs(sheetStiffness);
var cardMs = springMs(cardStiffness);
var rowMs = springMs(rowStiffness);
var leaveMs = springMs(leaveStiffness);
