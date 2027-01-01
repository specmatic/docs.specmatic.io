import React, { useEffect } from 'react';

export function RuleDetailsTargetHighlight(): React.ReactElement | null {
  useEffect(() => {
    const focusRuleFromHash = () => {
      const rawHash = window.location.hash;
      if (!rawHash || rawHash.length < 2) return;

      const id = decodeURIComponent(rawHash.slice(1));
      const target = document.getElementById(id);
      if (!target) return;

      document.querySelectorAll('.rule-detail-highlight').forEach((el) => {
        el.classList.remove('rule-detail-highlight');
      });

      window.requestAnimationFrame(() => {
        target.scrollIntoView({ behavior: 'smooth', block: 'center' });
        target.classList.add('rule-detail-highlight');
      });
    };

    // Delay slightly on initial load so it overrides Docusaurus's default top-anchor jump.
    const initialTimer = window.setTimeout(focusRuleFromHash, 120);
    window.addEventListener('hashchange', focusRuleFromHash);

    return () => {
      window.clearTimeout(initialTimer);
      window.removeEventListener('hashchange', focusRuleFromHash);
    };
  }, []);

  return null;
}
