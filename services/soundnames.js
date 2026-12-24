.pragma library
// Outputs of one sound card all start with its name ("Raptor Lake-P/U/H cAVS Speaker"): `short(name, others)` is what
// is left without the words they share. A name that is alone, or would lose all of itself, stays.
function short(name, others) {
    const own = name.split(" ");
    const kin = others.filter(o => o !== name && o.split(" ")[0] === own[0]).map(o => o.split(" "));
    if (!kin.length)
        return name;
    let n = 0;
    while (n < own.length && kin.every(k => k[n] === own[n]))
        n++;
    // "DisplayPort 1", not "1".
    while (n > 0 && (n >= own.length || /^\d/.test(own[n])))
        n--;
    return own.slice(n).join(" ");
}
