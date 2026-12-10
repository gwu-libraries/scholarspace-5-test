import { WorkThumbnail } from "../bundles/work-thumbnail";

let ReactOnRails;
try {
  // eslint-disable-next-line global-require
  const required = require("react-on-rails");
  ReactOnRails = required.default || required;
} catch (e) {
  ReactOnRails = window.ReactOnRails;
}

ReactOnRails.register({
  WorkThumbnail,
});

if (document.readyState === "complete") {
  ReactOnRails.reactOnRailsPageLoaded();
}
