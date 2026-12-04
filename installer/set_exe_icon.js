// يبدل أيقونة ملف exe ومعلومات الإصدار (بدون Wine) — يُستخدم على قالب Godot قبل التصدير
// node set_exe_icon.js <exe> <icon.ico> <version>
const fs = require('fs');
const ResEdit = require('resedit');
const [exe, icoPath, version = '1.0.0'] = process.argv.slice(2);
const exeObj = ResEdit.NtExecutable.from(fs.readFileSync(exe), { ignoreCert: true });
const res = ResEdit.NtExecutableResource.from(exeObj);
const ico = ResEdit.Data.IconFile.from(fs.readFileSync(icoPath));
const groups = ResEdit.Resource.IconGroupEntry.fromEntries(res.entries);
if (groups.length === 0) {
  ResEdit.Resource.IconGroupEntry.replaceIconsForResource(res.entries, 1, 1033, ico.icons.map(i => i.data));
} else {
  for (const g of groups) {
    ResEdit.Resource.IconGroupEntry.replaceIconsForResource(res.entries, g.id, g.lang, ico.icons.map(i => i.data));
  }
}
const v = version.split('.').map(Number);
let vis = ResEdit.Resource.VersionInfo.fromEntries(res.entries);
const vi = vis.length ? vis[0] : ResEdit.Resource.VersionInfo.createEmpty();
const lang = vis.length ? (vi.getAllLanguagesForStringValues()[0] || { lang: 1033, codepage: 1200 }) : { lang: 1033, codepage: 1200 };
vi.setFileVersion(v[0], v[1], v[2], 0, lang.lang);
vi.setProductVersion(v[0], v[1], v[2], 0, lang.lang);
vi.setStringValues(lang, {
  FileDescription: 'IBRA DRIVE', ProductName: 'IBRA DRIVE', CompanyName: 'IBRAPROGRAM',
  LegalCopyright: 'برمجة وتطوير ابراهيم الخزرجي - ibraprogram.netlify.app',
  OriginalFilename: 'IBRA_DRIVE.exe', InternalName: 'IBRA DRIVE', FileVersion: version, ProductVersion: version,
});
vi.outputToResourceEntries(res.entries);
res.outputResource(exeObj);
fs.writeFileSync(exe, Buffer.from(exeObj.generate()));
console.log('icon groups replaced:', groups.map(g => g.id).join(',') || '1 (new)', '→', exe);
