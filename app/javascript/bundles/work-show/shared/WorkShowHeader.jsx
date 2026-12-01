import React from 'react';
import PropTypes from 'prop-types';
import facetUrl from './facetUrl';
import * as styles from './WorkShowHeader.module.css';

const WorkShowHeader = ({ title, creators = [], catalogPath, affiliation, descriptions = [], abstracts = [] }) => (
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
    {descriptions.map((description, index) => (
      // eslint-disable-next-line react/no-danger
      <p key={`description-${index}`} className={styles.description}>
        <span className={styles.label}>Description:</span>{' '}
        <span dangerouslySetInnerHTML={{ __html: description }} />
      </p>
    ))}
    {abstracts.map((abstract, index) => (
      // eslint-disable-next-line react/no-danger
      <p key={`abstract-${index}`} className={styles.description}>
        <span className={styles.label}>Abstract:</span>{' '}
        <span dangerouslySetInnerHTML={{ __html: abstract }} />
      </p>
    ))}
  </header>
);

WorkShowHeader.propTypes = {
  title: PropTypes.string.isRequired,
  creators: PropTypes.arrayOf(PropTypes.string),
  catalogPath: PropTypes.string.isRequired,
  affiliation: PropTypes.string,
  descriptions: PropTypes.arrayOf(PropTypes.string),
  abstracts: PropTypes.arrayOf(PropTypes.string),
};

export default WorkShowHeader;
