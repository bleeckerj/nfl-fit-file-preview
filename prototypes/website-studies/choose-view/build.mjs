// Keep the original study command pointed at the website's single editable source.
import { buildPreview } from '../../../../nfl-backoffice/scripts/preview-fit-preview.mjs'

await buildPreview(new URL('../../../.build/ViewStudy/software/fit-preview/', import.meta.url))
