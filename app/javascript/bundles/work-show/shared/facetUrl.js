export default function facetUrl(catalogPath, facet, value) {
  const separator = catalogPath.includes('?') ? '&' : '?';
  return `${catalogPath}${separator}f%5B${encodeURIComponent(facet)}%5D%5B%5D=${encodeURIComponent(value)}`;
}
