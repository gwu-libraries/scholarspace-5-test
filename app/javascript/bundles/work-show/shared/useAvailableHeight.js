import { useEffect, useRef } from 'react';

// Sets --work-show-available-height to the window space below the element's
// position in the page, so its contents can fill the screen without scrolling.
const useAvailableHeight = () => {
  const ref = useRef(null);

  useEffect(() => {
    const element = ref.current;
    const update = () => {
      const top = element.getBoundingClientRect().top + window.scrollY;
      element.style.setProperty('--work-show-available-height', `${window.innerHeight - top}px`);
    };

    update();
    window.addEventListener('resize', update);
    return () => window.removeEventListener('resize', update);
  }, []);

  return ref;
};

export default useAvailableHeight;
