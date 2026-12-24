.pragma library
// Finds the place that a person means. The search of open-meteo knows only the bare name of a town or a post code, so
// "Springfield MA", "Springfield, Massachusetts 01103" and "Paris, France" are cut: `queries(text)` is what to ask, one after the other,
// and `pick(results, text, query)` the answer that has the rest of the words, or null.
const states = "AL:Alabama AK:Alaska AZ:Arizona AR:Arkansas CA:California CO:Colorado CT:Connecticut DE:Delaware DC:District_of_Columbia FL:Florida GA:Georgia HI:Hawaii ID:Idaho IL:Illinois IN:Indiana IA:Iowa KS:Kansas KY:Kentucky LA:Louisiana ME:Maine MD:Maryland MA:Massachusetts MI:Michigan MN:Minnesota MS:Mississippi MO:Missouri MT:Montana NE:Nebraska NV:Nevada NH:New_Hampshire NJ:New_Jersey NM:New_Mexico NY:New_York NC:North_Carolina ND:North_Dakota OH:Ohio OK:Oklahoma OR:Oregon PA:Pennsylvania RI:Rhode_Island SC:South_Carolina SD:South_Dakota TN:Tennessee TX:Texas UT:Utah VT:Vermont VA:Virginia WA:Washington WV:West_Virginia WI:Wisconsin WY:Wyoming AB:Alberta BC:British_Columbia MB:Manitoba NB:New_Brunswick NL:Newfoundland_and_Labrador NS:Nova_Scotia ON:Ontario PE:Prince_Edward_Island QC:Quebec SK:Saskatchewan".split(" ").reduce((all, s) => {
    const [short, name] = s.split(":");
    all[short.toLowerCase()] = name.replace(/_/g, " ").toLowerCase();
    return all;
}, {});

function plain(text) {
    return String(text ?? "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f.]/g, "");
}
function split(text) {
    return plain(text).split(/[\s,;]+/).filter(w => w);
}
// The whole text, then one word less at a time, then the post code alone.
function queries(text) {
    const words = text.trim().split(/[\s,;]+/).filter(w => w), codes = words.filter(w => /\d/.test(w)), names = words.filter(w => !/\d/.test(w));
    const found = [];
    for (let n = names.length; n > 0; n--)
        found.push(names.slice(0, n).join(" "));
    return [...new Set(found.concat(codes))].slice(0, 6);
}
function pick(results, text, query) {
    const asked = split(query), rest = split(text).filter(w => !asked.includes(w));
    let best = null, most = -1;
    for (const r of results ?? []) {
        const about = split([r.name, r.admin1, r.admin2, r.country, r.country_code].join(" ")).concat((r.postcodes ?? []).map(plain));
        const region = plain(r.admin1), fits = w => about.includes(w) || region !== "" && states[w] === region || w === "usa" && r.country_code === "US" || w === "uk" && r.country_code === "GB";
        // A post code that the place does not list does not count against it.
        const n = rest.filter(fits).length, needs = rest.filter(w => !/\d/.test(w)).length, names = rest.filter(w => !/\d/.test(w) && fits(w)).length;
        if (names === needs && n > most) {
            best = r;
            most = n;
        }
    }
    return best;
}
