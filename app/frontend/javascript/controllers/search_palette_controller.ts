import { Controller } from '@hotwired/stimulus'
import { Modal } from 'bootstrap'

interface Entry {
  name: string
  path: string
}

type Group = 'models' | 'collections' | 'creators'

const GROUPS: Group[] = ['models', 'collections', 'creators']
const MAX_PER_GROUP = 8

// Connects to data-controller="search-palette"
// Quick search over an index embedded in the page. Opens on Cmd+K / Ctrl+K
// (and from any button with data-bs-toggle="modal" data-bs-target="#search-palette").
export default class extends Controller {
  static targets = ['input', 'results']
  static values = {
    index: Object,
    searchUrl: String,
    labels: Object
  }

  declare readonly inputTarget: HTMLInputElement
  declare readonly resultsTarget: HTMLElement
  declare indexValue: Partial<Record<Group, Entry[]>>
  declare searchUrlValue: string
  declare labelsValue: Record<string, string>

  activeIndex = 0

  // Bound here: Stimulus action descriptors treat dots as key filters, so
  // "shown.bs.modal->..." can't be declared in data-action.
  readonly onShown = (): void => { this.opened() }

  connect (): void {
    this.element.addEventListener('shown.bs.modal', this.onShown)
    this.render()
  }

  disconnect (): void {
    this.element.removeEventListener('shown.bs.modal', this.onShown)
  }

  get modal (): Modal {
    return Modal.getOrCreateInstance(this.element)
  }

  hotkey (event: KeyboardEvent): void {
    if ((event.metaKey || event.ctrlKey) && !event.altKey && !event.shiftKey && event.key.toLowerCase() === 'k') {
      event.preventDefault()
      this.modal.toggle()
    }
  }

  opened (): void {
    this.inputTarget.focus()
    this.inputTarget.select()
  }

  // Hide before Turbo snapshots the page, so back/forward never restores an open palette.
  close (): void {
    Modal.getInstance(this.element)?.hide()
  }

  filter (): void {
    this.activeIndex = 0
    this.render()
  }

  navigate (event: KeyboardEvent): void {
    const options = this.options
    if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
      event.preventDefault()
      if (options.length === 0) return
      const step = event.key === 'ArrowDown' ? 1 : -1
      this.activeIndex = (this.activeIndex + step + options.length) % options.length
      this.highlight()
    } else if (event.key === 'Enter') {
      event.preventDefault()
      options[this.activeIndex]?.click()
    }
  }

  get options (): HTMLAnchorElement[] {
    return Array.from(this.resultsTarget.querySelectorAll<HTMLAnchorElement>('[role="option"]'))
  }

  highlight (): void {
    this.options.forEach((option, i) => {
      const active = i === this.activeIndex
      option.classList.toggle('active', active)
      option.setAttribute('aria-selected', active.toString())
      if (active) {
        this.inputTarget.setAttribute('aria-activedescendant', option.id)
        option.scrollIntoView({ block: 'nearest' })
      }
    })
  }

  render (): void {
    const query = this.inputTarget.value.trim()
    const needle = query.toLowerCase()
    const fragment = document.createDocumentFragment()
    this.inputTarget.removeAttribute('aria-activedescendant')

    if (needle === '') {
      fragment.appendChild(this.message(this.labelsValue.hint))
      this.resultsTarget.replaceChildren(fragment)
      return
    }

    let count = 0
    for (const group of GROUPS) {
      const matches = (this.indexValue[group] ?? [])
        .filter((entry) => entry.name.toLowerCase().includes(needle))
        .slice(0, MAX_PER_GROUP)
      if (matches.length === 0) continue
      const heading = document.createElement('div')
      heading.className = 'search-palette-heading small text-body-secondary text-uppercase fw-semibold px-2 pt-2 pb-1'
      heading.setAttribute('role', 'presentation')
      heading.textContent = this.labelsValue[group] ?? group
      fragment.appendChild(heading)
      for (const entry of matches) {
        fragment.appendChild(this.option(entry.name, entry.path, count++))
      }
    }

    if (count === 0) {
      fragment.appendChild(this.message(this.labelsValue.empty))
    }
    // Always offer the full-text model search (replaces the old navbar search box).
    const url = `${this.searchUrlValue}?q=${encodeURIComponent(query)}`
    const label = (this.labelsValue.search_all ?? '%{query}').replace('%{query}', query)
    fragment.appendChild(this.option(label, url, count, 'search'))

    this.resultsTarget.replaceChildren(fragment)
    this.highlight()
  }

  option (text: string, path: string, index: number, icon?: string): HTMLAnchorElement {
    const link = document.createElement('a')
    link.href = path
    link.id = `search-palette-option-${index}`
    link.className = 'search-palette-option list-group-item list-group-item-action border-0 rounded text-truncate'
    link.setAttribute('role', 'option')
    link.setAttribute('aria-selected', 'false')
    link.addEventListener('mouseenter', () => {
      this.activeIndex = index
      this.highlight()
    })
    if (icon !== undefined) {
      const i = document.createElement('i')
      i.className = `bi bi-${icon} me-2`
      i.setAttribute('aria-hidden', 'true')
      link.appendChild(i)
    }
    link.appendChild(document.createTextNode(text))
    return link
  }

  message (text: string | undefined): HTMLElement {
    const p = document.createElement('p')
    p.className = 'text-body-secondary small px-2 py-3 mb-0 text-center'
    p.textContent = text ?? ''
    return p
  }
}
