import { writeFileSync } from "node:fs";

const [output, tag, displayVersion, bundleVersion, signature, length] = process.argv.slice(2);
const fail = message => {
  console.error(message);
  process.exit(1);
};

if (!output || !/^macos-\d+\.\d+\.\d+$/.test(tag ?? "")) fail("Tag macOS non valido.");
if (!/^\d+\.\d+\.\d+$/.test(displayVersion ?? "")) fail("Versione macOS non valida.");
if (!/^\d+$/.test(bundleVersion ?? "")) fail("Build macOS non valida.");
if (!/^[A-Za-z0-9+/]{86}==$/.test(signature ?? "")) fail("Firma Ed25519 non valida.");
if (!/^\d+$/.test(length ?? "") || Number(length) <= 0) fail("Dimensione archivio non valida.");
if (tag !== `macos-${displayVersion}`) fail("Il tag non corrisponde alla versione dell'app.");

const archiveURL = `https://github.com/emil2699-lab/BlueSpherix/releases/download/${tag}/BlueSpherix-macOS.zip`;
const appcast = `<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Aggiornamenti BlueSpherix per macOS</title>
    <link>https://github.com/emil2699-lab/BlueSpherix/releases</link>
    <description>Aggiornamenti verificati dell'app BlueSpherix.</description>
    <language>it</language>
    <item>
      <title>BlueSpherix ${displayVersion}</title>
      <pubDate>${new Date().toUTCString()}</pubDate>
      <description><![CDATA[Sincronizzazione Myfxbook protetta e aggiornamenti automatici firmati.]]></description>
      <sparkle:version>${bundleVersion}</sparkle:version>
      <sparkle:shortVersionString>${displayVersion}</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>15.0</sparkle:minimumSystemVersion>
      <enclosure url="${archiveURL}" length="${length}" type="application/octet-stream" sparkle:edSignature="${signature}" />
    </item>
  </channel>
</rss>
`;

writeFileSync(output, appcast, { encoding: "utf8", mode: 0o644 });
