import { useEffect, useRef } from 'react'
import { MergeView } from '@codemirror/merge'
import { EditorView, keymap, lineNumbers } from '@codemirror/view'
import { EditorState, Annotation } from '@codemirror/state'
import { defaultKeymap, history, historyKeymap } from '@codemirror/commands'
import { docTheme, selectedText } from './codemirror.js'

const External = Annotation.define()

// Side-by-side diff. Left = compare version (read-only). Right = current
// document (editable); the current document is ALWAYS the right pane. Selecting
// text in the right pane reports it via onQuote.
export default function SplitCompare({ leftText, rightText, onChangeRight, onQuote }) {
  const host = useRef(null)
  const mergeRef = useRef(null)
  const onChangeRef = useRef(onChangeRight)
  const onQuoteRef = useRef(onQuote)
  onChangeRef.current = onChangeRight
  onQuoteRef.current = onQuote

  useEffect(() => {
    const rightUpdates = EditorView.updateListener.of((u) => {
      if (u.docChanged && u.transactions.some((t) => !t.annotation(External))) {
        onChangeRef.current?.(u.state.doc.toString())
      }
      if (u.selectionSet || u.docChanged) {
        onQuoteRef.current?.(selectedText(u.state))
      }
    })
    const common = [EditorView.lineWrapping, lineNumbers(), docTheme]
    const merge = new MergeView({
      parent: host.current,
      a: {
        doc: leftText ?? '',
        extensions: [...common, EditorState.readOnly.of(true), EditorView.editable.of(false)]
      },
      b: {
        doc: rightText ?? '',
        extensions: [...common, history(), keymap.of([...defaultKeymap, ...historyKeymap]), rightUpdates]
      },
      highlightChanges: true,
      gutter: true
    })
    mergeRef.current = merge
    return () => merge.destroy()
  }, [leftText])

  // Keep the right side in sync with external updates (e.g. live streaming).
  useEffect(() => {
    const view = mergeRef.current?.b
    if (!view) return
    const current = view.state.doc.toString()
    if (rightText === current) return
    view.dispatch({
      changes: { from: 0, to: current.length, insert: rightText ?? '' },
      annotations: External.of(true)
    })
  }, [rightText])

  // The shared .cm-mergeView container scrolls both panes together.
  return <div className="cm-merge-host" ref={host} />
}
