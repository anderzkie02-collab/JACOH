const fs = require("node:fs");
const path = require("node:path");
const index = require("../public/locations/index.json");
const knownAreas = new Set(index.regions.flatMap(region => [...region.provinces, ...region.independent]).map(area => area.code));
const areas = new Map();
function invalid(message) { return Object.assign(new Error(message), { statusCode: 400 }); }
function phoneNumber(value, required = true) {
  const raw = String(value || "").trim();
  if (!raw && !required) return "";
  if (!/^\+?[\d\s()-]+$/.test(raw)) throw invalid("Enter an 11-digit contact number.");
  let digits = raw.replace(/\D/g, "");
  if (digits.length === 12 && digits.startsWith("63")) digits = "0" + digits.slice(2);
  if (!/^\d{11}$/.test(digits)) throw invalid("Enter an 11-digit contact number.");
  return digits;
}
function deliveryAddress(body, required = true) {
  const provinceCode = String(body.provinceCode || "");
  const cityCode = String(body.cityCode || "");
  const barangayCode = String(body.barangayCode || "");
  if (!required && !provinceCode && !cityCode && !barangayCode) return null;
  if (!knownAreas.has(provinceCode)) throw invalid("Choose a valid province or area.");
  if (!areas.has(provinceCode)) areas.set(provinceCode, JSON.parse(fs.readFileSync(path.join(__dirname, "../public/locations/areas", provinceCode + ".json"), "utf8")));
  const area = areas.get(provinceCode);
  const city = area.cities.find(item => item.code === cityCode);
  if (!city) throw invalid("Choose a city or municipality in the selected province / area.");
  const barangay = city.barangays.find(item => item[0] === barangayCode);
  if (!barangay) throw invalid("Choose a barangay in the selected city or municipality.");
  const street = String(body.address || "").trim();
  if (!street || street.length > 180) throw invalid("Enter a street address of up to 180 characters.");
  const formattedStreet = street + ", " + barangay[1];
  const formattedCity = city.name === area.name ? city.name : city.name + ", " + area.name;
  if (formattedStreet.length > 255 || formattedCity.length > 120) throw invalid("This delivery address is too long. Please shorten the street address.");
  return { provinceCode, province: area.name, cityCode, city: city.name, barangayCode, barangay: barangay[1], street, formattedStreet, formattedCity };
}
module.exports = { phoneNumber, deliveryAddress };
