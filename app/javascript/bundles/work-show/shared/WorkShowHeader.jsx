import React from 'react';
import PropTypes from 'prop-types';
import facetUrl from './facetUrl';
import * as styles from './WorkShowHeader.module.css';

const WorkShowHeader = ({ title, creators = [], catalogPath, affiliation }) => (
  <header className={styles.header}>
    {affiliation && <div className={styles.affiliation}>{affiliation}</div>}
    <h1 className={styles.title}>{title}</h1>
    {creators.length > 0 && (
      <p className={styles.creators}>
        <span className={styles.label}>Creator:</span>{' '}
        {creators.map((creator, index) => (
          <React.Fragment key={creator}>
            {index > 0 && ', '}
            <a href={facetUrl(catalogPath, 'creator_sim', creator)}>{creator}</a>
          </React.Fragment>
        ))}
      </p>
    )}
  </header>
);

WorkShowHeader.propTypes = {
  title: PropTypes.string.isRequired,
  creators: PropTypes.arrayOf(PropTypes.string),
  catalogPath: PropTypes.string.isRequired,
  affiliation: PropTypes.string,
};

export default WorkShowHeader;
