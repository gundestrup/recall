# Import/Export Authorization Rules

## Overview

The import/export functionality has strict authorization rules based on user roles and ownership.

## Export Permissions

### Guests (Not Logged In)
- ✅ Can export **published piles** in **published categories**
- ✅ Only exports **published cards** from those piles
- ❌ Cannot export unpublished piles
- ❌ Cannot export unpublished cards

### Logged-In Users
- ✅ Can export **published piles** in **published categories**
- ✅ Can export **their own piles** (published or unpublished)
- ✅ When exporting their own pile: exports **all cards** (published + unpublished)
- ✅ When exporting others' piles: only exports **published cards**
- ❌ Cannot export other users' unpublished piles

### Admins
- ✅ Can export **any pile**
- ✅ Exports **all cards** (published + unpublished)
- ✅ Full access to all content

## Import Permissions

### Guests (Not Logged In)
- ❌ **Cannot import** - must be logged in

### Logged-In Users
- ✅ Can import to their **own published piles in public categories**
- ✅ Must own the pile and the full publication chain must be public
- ❌ Cannot import to other users' piles

### Admins
- ✅ Can import to **any pile**
- ✅ Full import access

## Implementation Details

### Authorization Checks
All import/export actions use CanCanCan's `authorize!` method:
```ruby
authorize! :export, @pile  # For exports
authorize! :import, @pile  # For imports
```

### Card Filtering
`PilesController#export_pile` authorizes the pile before selecting cards:
1. **Admin or pile owner**: All cards (published + unpublished)
2. **Other authorized users and guests**: Only published cards

### Security Features
- Exports accept GET (the links on the pile page) and POST, so the ability check protects them
- CSRF token protection on all forms
- CanCanCan authorization enforced
- Card-level filtering based on permissions
- Clear error messages for unauthorized access

## Error Messages

### Export Denied
- "You don't have permission to export this pile."

### File Refused
- "The file is larger than 5 MB." (`PilesController::MAX_IMPORT_BYTES`)
- "No file selected for import."

### Import Denied
- "You must be logged in and own a published pile in a public category to import cards."

## Examples

### Guest User
```
Can export: Public pile "Medicine Basics" → Only published cards
Cannot export: Unpublished pile "My Private Notes"
Cannot import: Any pile
```

### Regular User (owns "My Pile")
```
Can export: "My Pile" → All cards (published + unpublished)
Can export: Public pile "Medicine Basics" → Only published cards
Can import: Published pile in a public category → Yes
Cannot import: Unpublished pile or private category → No
Cannot import: Other user's pile → No
```

### Admin
```
Can export: Any pile → All cards
Can import: Any pile → Yes
Full access to all content
```

## File Formats

All three formats (CSV, JSON, XML) follow the same authorization rules:
- CSV: Plain text export
- JSON: Rich text export with HTML
- XML: Rich text export with CDATA

## Testing

Authorization tests should verify:
1. Guests can export published piles (published cards only)
2. Users can export their own piles (all cards)
3. Users can export public piles (published cards only)
4. Guests cannot import
5. Users can import to their own published piles in public categories
6. Admins have full access

## Related documentation

- [Authentication Guide](authentication.md) — roles and abilities
- [Security Policy](../SECURITY.md)

---

[Documentation Index](README.md)
