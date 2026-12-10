import React from 'react';
import PropTypes from 'prop-types';
import * as styles from './ToolsPanel.module.css';

const ToolsPanel = ({ open, onToggle, footer = null, children }) => (
  <div className={`${styles.column} ${open ? '' : styles.columnClosed}`}>
    <aside id="work-show-tools" className={styles.panel} aria-label="Work tools" hidden={!open}>
      <div className={styles.scrollArea}>
        {children}
      </div>
      {footer && <div className={styles.footer}>{footer}</div>}
    </aside>
    <button
      type="button"
      className={styles.tab}
      aria-expanded={open}
      aria-controls="work-show-tools"
      aria-label={open ? 'Hide search and information' : 'Show search and metadata'}
      title={open ? 'Hide search and information' : 'Show search and metadata'}
      onClick={onToggle}
    >
      <span className={`fa ${open ? 'fa-chevron-left' : 'fa-chevron-right'}`} aria-hidden="true" />
    </button>
  </div>
);

ToolsPanel.propTypes = {
  open: PropTypes.bool.isRequired,
  onToggle: PropTypes.func.isRequired,
  footer: PropTypes.node,
  children: PropTypes.node.isRequired,
};

export default ToolsPanel;
