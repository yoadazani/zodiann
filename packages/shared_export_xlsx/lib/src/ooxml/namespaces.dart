/// The XML namespace, relationship and content-type identifiers every OOXML
/// part declares. They name a vocabulary and are never fetched. This is the
/// only file in the repository whose production code may hold these URLs:
/// `test/architecture/no_runtime_loading_test.dart` exempts exactly these four
/// strings here and nowhere else.
library;

/// The spreadsheetml main namespace (`workbook`, `worksheet`, `styleSheet`).
const spreadsheetMlNamespace =
    'http://schemas.openxmlformats.org/spreadsheetml/2006/main';

/// The `r:` namespace of relationship ids and the relationship types.
const officeRelationshipsNamespace =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships';

/// The namespace of `.rels` parts.
const packageRelationshipsNamespace =
    'http://schemas.openxmlformats.org/package/2006/relationships';

/// The namespace of `[Content_Types].xml`.
const contentTypesNamespace =
    'http://schemas.openxmlformats.org/package/2006/content-types';
