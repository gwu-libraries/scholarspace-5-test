import React from 'react';
import PropTypes from 'prop-types';

import FilePanelRow from './FilePanelRow';
import * as styles from './FilePanel.module.css';

const FilePanelTable = ({ members, onViewMember = undefined, showViewColumn = true }) => (
  <table className={`table table-sm ${styles.fileTable}`}>
    <thead>
      <tr>
        {showViewColumn && <th className={styles.cellView}>View</th>}
        <th className={styles.cellThumbnail}>Thumbnail</th>
        <th>Title</th>
        <th>Date Uploaded</th>
        <th>Download</th>
      </tr>
    </thead>
    <tbody>
      {members.map((member) => (
        <FilePanelRow
          key={member.id}
          member={member}
          onViewMember={onViewMember}
          showViewColumn={showViewColumn}
        />
      ))}
    </tbody>
  </table>
);

FilePanelTable.propTypes = {
  members: PropTypes.arrayOf(PropTypes.object).isRequired,
  onViewMember: PropTypes.func,
  showViewColumn: PropTypes.bool,
};

export default FilePanelTable;
