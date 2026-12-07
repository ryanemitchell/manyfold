import { Controller } from '@hotwired/stimulus'

const STORAGE_KEY = 'mf-density'
const COMPACT_CLASS = 'density-compact'

// Connects to data-controller="density"
// Toggles a compact layout for model grids; the choice lives in localStorage.
export default class extends Controller {
  static targets = ['icon', 'label']
  static values = {
    compactLabel: String,
    comfortableLabel: String
  }

  declare readonly iconTarget: HTMLElement
  declare readonly hasIconTarget: boolean
  declare readonly labelTarget: HTMLElement
  declare readonly hasLabelTarget: boolean
  declare compactLabelValue: string
  declare comfortableLabelValue: string

  connect (): void {
    this.apply(this.stored() === 'compact')
  }

  toggle (): void {
    const compact = !document.body.classList.contains(COMPACT_CLASS)
    try {
      window.localStorage.setItem(STORAGE_KEY, compact ? 'compact' : 'comfortable')
    } catch {
      // Storage unavailable (private mode etc.): still toggle for this page
    }
    this.apply(compact)
  }

  stored (): string | null {
    try {
      return window.localStorage.getItem(STORAGE_KEY)
    } catch {
      return null
    }
  }

  apply (compact: boolean): void {
    document.body.classList.toggle(COMPACT_CLASS, compact)
    this.element.setAttribute('aria-pressed', compact.toString())
    if (this.hasIconTarget) {
      this.iconTarget.classList.toggle('bi-grid-3x3-gap', compact)
      this.iconTarget.classList.toggle('bi-grid', !compact)
    }
    if (this.hasLabelTarget) {
      this.labelTarget.textContent = compact ? this.compactLabelValue : this.comfortableLabelValue
    }
  }
}
