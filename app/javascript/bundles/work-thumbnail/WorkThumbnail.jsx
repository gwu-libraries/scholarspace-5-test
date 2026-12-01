import React, { useState } from 'react';
import PropTypes from 'prop-types';
import * as styles from './WorkThumbnail.module.css';

const Placeholder = ({ altText }) => (
  <span className={styles.placeholder} role="img" aria-label={altText}>
    <svg
      className={styles.placeholderIcon}
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      strokeWidth="1.5"
      strokeLinecap="round"
      strokeLinejoin="round"
      aria-hidden="true"
      focusable="false"
    >
      <rect x="3" y="3" width="18" height="18" rx="2" />
      <circle cx="8.5" cy="8.5" r="1.5" />
      <path d="m21 15-5-5L5 21" />
    </svg>
  </span>
);

Placeholder.propTypes = {
  altText: PropTypes.string.isRequired,
};

const WorkThumbnail = ({ thumbnailUrl, workUrl, altText = 'Thumbnail' }) => {
  const [failed, setFailed] = useState(false);
  const showPlaceholder = !thumbnailUrl || failed;

  const image = showPlaceholder ? (
    <Placeholder altText={altText} />
  ) : (
    <img
      className={styles.image}
      src={thumbnailUrl}
      alt={altText}
      loading="lazy"
      onError={() => setFailed(true)}
    />
  );

  if (!workUrl) {
    return <div className={styles.thumbnail}>{image}</div>;
  }

  return (
    <a className={styles.thumbnail} href={workUrl}>
      {image}
    </a>
  );
};

WorkThumbnail.propTypes = {
  thumbnailUrl: PropTypes.string,
  workUrl: PropTypes.string,
  altText: PropTypes.string,
};

export default WorkThumbnail;
