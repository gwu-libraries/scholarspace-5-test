import React, { useRef, useState } from 'react';
import PropTypes from 'prop-types';
import * as styles from './PanelTabs.module.css';

// all panels stay mounted & state stays the same while they're not active
// this way users swap to about/files and back after searching and still see what they searched for
const PanelTabs = ({ label, tabs, initialTabId = undefined }) => {
  const [activeId, setActiveId] = useState(initialTabId || tabs[0].id);
  const buttons = useRef({});

  const onKeyDown = (event) => {
    const step = { ArrowLeft: -1, ArrowRight: 1 }[event.key];
    if (!step) return;

    event.preventDefault();
    const index = tabs.findIndex((tab) => tab.id === activeId);
    const next = tabs[(index + step + tabs.length) % tabs.length].id;
    setActiveId(next);
    buttons.current[next].focus();
  };

  return (
    <div>
      <div className={`nav nav-tabs ${styles.tabList}`} role="tablist" aria-label={label}>
        {tabs.map((tab) => (
          <button
            key={tab.id}
            ref={(element) => { buttons.current[tab.id] = element; }}
            type="button"
            role="tab"
            id={`work-show-tab-${tab.id}`}
            aria-controls={`work-show-tabpanel-${tab.id}`}
            aria-selected={tab.id === activeId}
            tabIndex={tab.id === activeId ? 0 : -1}
            className={`nav-link ${styles.tab} ${tab.id === activeId ? 'active' : ''}`}
            onClick={() => setActiveId(tab.id)}
            onKeyDown={onKeyDown}
          >
            {tab.label}
          </button>
        ))}
      </div>
      {tabs.map((tab) => (
        <div
          key={tab.id}
          role="tabpanel"
          id={`work-show-tabpanel-${tab.id}`}
          aria-labelledby={`work-show-tab-${tab.id}`}
          hidden={tab.id !== activeId}
        >
          {tab.content}
        </div>
      ))}
    </div>
  );
};

PanelTabs.propTypes = {
  label: PropTypes.string.isRequired,
  initialTabId: PropTypes.string,
  tabs: PropTypes.arrayOf(PropTypes.shape({
    id: PropTypes.string.isRequired,
    label: PropTypes.string.isRequired,
    content: PropTypes.node.isRequired,
  })).isRequired,
};

export default PanelTabs;
