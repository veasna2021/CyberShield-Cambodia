"use client";

import * as React from "react";

/**
 * Runs an async loader callback on mount and whenever its dependencies change,
 * avoiding synchronous setState inside the effect body and cleanly canceling
 * pending triggers on unmount or rapid dependency updates.
 */
export function useEffectLoad(load: () => Promise<unknown> | void) {
  React.useEffect(() => {
    let cancelled = false;
    const timer = window.setTimeout(() => {
      if (!cancelled) {
        void load();
      }
    }, 0);
    return () => {
      cancelled = true;
      window.clearTimeout(timer);
    };
  }, [load]);
}
