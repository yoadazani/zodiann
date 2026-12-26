import 'package:xml/xml.dart';

/// Parses [xml] (throws on a malformed document) and checks it starts with
/// the XML declaration the spreadsheet parts carry.
XmlDocument parseOoxml(String xml) {
  expect0(
    xml.startsWith('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'),
    'part must start with the XML declaration',
  );
  return XmlDocument.parse(xml);
}

void expect0(bool ok, String message) {
  if (!ok) throw StateError(message);
}

/// The names of the child elements of [e], in document order.
List<String> childNames(XmlElement e) => [
  for (final c in e.childElements) c.name.local,
];
