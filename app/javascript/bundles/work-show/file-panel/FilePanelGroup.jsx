import React, { useState } from 'react';
import PropTypes from 'prop-types';
import * as styles from './FilePanel.module.css';

const FilePanelGroup = ({ label, count, children, defaultOpen = true, headerActions = null }) => {
  const [open, setOpen] = useState(defaultOpen !== false);

  return (
    <div className={styles.groupRoot}>
      <div className={styles.groupHeader}>
        <button
          type="button"
          onClick={() => setOpen((value) => !value)}
          className={styles.groupToggle}
          aria-expanded={open}
        >
          <span className={styles.groupArrow} aria-hidden="true">{open ? '\u25BE' : '\u25B8'}</span>
          {`${label} (${count})`}
        </button>
        {headerActions && <div className={styles.groupHeaderActions}>{headerActions}</div>}
      </div>
      {open && <div className={styles.groupChildren}>{children}</div>}
    </div>
  );
};

FilePanelGroup.propTypes = {
  label: PropTypes.string.isRequired,
  count: PropTypes.number.isRequired,
  children: PropTypes.node.isRequired,
  defaultOpen: PropTypes.bool,
  headerActions: PropTypes.node,
};

export default FilePanelGroup;
