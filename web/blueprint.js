/**
 * UIBlueprint - Universal UI Layout Debugging Overlay
 *
 * Usage:
 *   Script tag:    <script src="blueprint.js"></script> then UIBlueprint.activate()
 *   Console:       Paste this entire file into the browser console, then UIBlueprint.activate()
 *   Bookmarklet:   Create a bookmark with this URL (minify first):
 *                  javascript:void(fetch('https://your-host/blueprint.js').then(r=>r.text()).then(eval))
 *                  Or inline the minified source directly as: javascript:void((function(){...})())
 *
 * Layers (keyboard toggles):
 *   1 = Red:     Outlines + coordinates
 *   2 = Yellow:  Padding + margin
 *   3 = Blue:    Alignment / flex / grid / position / z-index / overflow
 *   4 = Magenta: Dimensions (width/height measurement lines)
 *   5 = Green:   Gaps (flex/grid gap visualization)
 *   0 = Toggle all text labels (keeps lines/diagrams)
 *   ` = Toggle all on/off
 *   Escape = Deactivate entirely
 *
 * API:
 *   UIBlueprint.activate(options?)   - options: { selector: '...' }
 *   UIBlueprint.deactivate()
 *   UIBlueprint.toggle(options?)
 */
(function () {
  'use strict';

  var DATA_ATTR = 'data-uibp';
  var active = false;
  var layers = { 1: [], 2: [], 3: [], 4: [], 5: [] };
  var layerOn = { 1: true, 2: true, 3: true, 4: true, 5: true };
  var labelsOn = true;
  var savedState = null;
  var outlinedEls = [];
  var originalOutlines = [];
  var originalPositions = [];
  var hud = null;
  var scrollTimer = null;
  var currentOptions = {};

  // --- Helpers ---

  function mk(tag, css) {
    var el = document.createElement(tag);
    el.style.cssText = css;
    el.setAttribute(DATA_ATTR, '1');
    return el;
  }

  function lbl(text, css) {
    var s = mk('span', css);
    s.textContent = text;
    s.classList.add('bp-label');
    return s;
  }

  function isBpEl(el) {
    return el.hasAttribute(DATA_ATTR) || el.classList.contains('bp-label');
  }

  function getTargetElements(selector) {
    if (selector) {
      return Array.from(document.querySelectorAll(selector)).filter(function (el) {
        return !isBpEl(el) && el.offsetWidth > 0 && el.offsetHeight > 0;
      });
    }
    return Array.from(document.querySelectorAll('*')).filter(function (el) {
      return !isBpEl(el) && el.offsetWidth > 0 && el.offsetHeight > 0;
    });
  }

  function debounce(fn, ms) {
    var timer;
    return function () {
      clearTimeout(timer);
      timer = setTimeout(fn, ms);
    };
  }

  // --- Layer builders ---

  function buildLayer1(elements) {
    elements.forEach(function (el) {
      var cs = getComputedStyle(el);
      var origPos = cs.position;
      if (origPos === 'static') {
        originalPositions.push({ el: el, pos: origPos });
        el.style.position = 'relative';
      }
      var origOutline = el.style.outline;
      originalOutlines.push({ el: el, outline: origOutline });
      outlinedEls.push(el);
      el.style.outline = '1px solid red';

      var rect = el.getBoundingClientRect();
      var c = lbl(
        Math.round(rect.x) + ',' + Math.round(rect.y),
        'position:absolute;top:0;left:0;font-size:9px;color:red;background:rgba(0,0,0,0.7);' +
        'padding:1px 3px;z-index:9999;pointer-events:none;line-height:1.2;font-family:monospace;'
      );
      el.appendChild(c);
      layers[1].push(c);
    });
  }

  function buildLayer2(elements) {
    elements.forEach(function (el) {
      var cs = getComputedStyle(el);
      var pt = parseInt(cs.paddingTop) || 0;
      var pr = parseInt(cs.paddingRight) || 0;
      var pb = parseInt(cs.paddingBottom) || 0;
      var pl = parseInt(cs.paddingLeft) || 0;
      var mt = parseInt(cs.marginTop) || 0;
      var mr = parseInt(cs.marginRight) || 0;
      var mb = parseInt(cs.marginBottom) || 0;
      var ml = parseInt(cs.marginLeft) || 0;

      var basePad =
        'background:rgba(255,220,0,0.15);pointer-events:none;z-index:9998;';
      var labelBase =
        'font-size:8px;color:#ffdc00;font-family:monospace;line-height:1;';

      if (pt > 0) {
        var d = mk(
          'div',
          'position:absolute;top:0;left:0;right:0;height:' +
            pt +
            'px;border-bottom:1px dashed rgba(255,220,0,0.6);' +
            basePad
        );
        d.appendChild(
          lbl(
            'p-top:' + pt,
            'position:absolute;top:1px;right:4px;' + labelBase
          )
        );
        el.appendChild(d);
        layers[2].push(d);
      }
      if (pb > 0) {
        var d = mk(
          'div',
          'position:absolute;bottom:0;left:0;right:0;height:' +
            pb +
            'px;border-top:1px dashed rgba(255,220,0,0.6);' +
            basePad
        );
        d.appendChild(
          lbl(
            'p-bot:' + pb,
            'position:absolute;bottom:1px;right:4px;' + labelBase
          )
        );
        el.appendChild(d);
        layers[2].push(d);
      }
      if (pl > 0) {
        var d = mk(
          'div',
          'position:absolute;top:0;left:0;bottom:0;width:' +
            pl +
            'px;border-right:1px dashed rgba(255,220,0,0.6);' +
            basePad
        );
        d.appendChild(
          lbl(
            'p-l:' + pl,
            'position:absolute;top:50%;left:2px;transform:translateY(-50%);' +
              labelBase
          )
        );
        el.appendChild(d);
        layers[2].push(d);
      }
      if (pr > 0) {
        var d = mk(
          'div',
          'position:absolute;top:0;right:0;bottom:0;width:' +
            pr +
            'px;border-left:1px dashed rgba(255,220,0,0.6);' +
            basePad
        );
        d.appendChild(
          lbl(
            'p-r:' + pr,
            'position:absolute;top:50%;right:2px;transform:translateY(-50%);' +
              labelBase
          )
        );
        el.appendChild(d);
        layers[2].push(d);
      }

      var hasMar = mt || mr || mb || ml;
      if (hasMar) {
        var parts = [];
        if (mt) parts.push('m-t:' + mt);
        if (mb) parts.push('m-b:' + mb);
        if (ml) parts.push('m-l:' + ml);
        if (mr) parts.push('m-r:' + mr);
        var m = lbl(
          parts.join(' '),
          'position:absolute;bottom:-12px;left:0;font-size:8px;color:#ffdc00;' +
            'background:rgba(0,0,0,0.7);padding:1px 3px;z-index:9999;pointer-events:none;' +
            'line-height:1.2;font-family:monospace;white-space:nowrap;'
        );
        el.appendChild(m);
        layers[2].push(m);
      }
    });
  }

  function buildLayer3(elements) {
    elements.forEach(function (el) {
      var cs = getComputedStyle(el);
      var parentCs = el.parentElement ? getComputedStyle(el.parentElement) : null;
      var rect = el.getBoundingClientRect();
      var parentRect = el.parentElement
        ? el.parentElement.getBoundingClientRect()
        : null;
      if (!parentRect) return;

      var info = [];
      var isFlexChild =
        parentCs &&
        (parentCs.display === 'flex' || parentCs.display === 'inline-flex');
      var isFlexParent =
        cs.display === 'flex' || cs.display === 'inline-flex';
      var isGridParent =
        cs.display === 'grid' || cs.display === 'inline-grid';
      var isGridChild =
        parentCs &&
        (parentCs.display === 'grid' || parentCs.display === 'inline-grid');

      if (isFlexChild) {
        var dir = parentCs.flexDirection || 'row';
        info.push(dir === 'column' ? 'col' : 'row');
        info.push(
          'J:' +
            (parentCs.justifyContent || 'flex-start')
              .replace('flex-', '')
              .replace('space-', 'sp-')
        );
        info.push(
          'A:' + (parentCs.alignItems || 'stretch').replace('flex-', '')
        );
      }
      if (isFlexParent && el.children.length > 0) {
        var dir = cs.flexDirection || 'row';
        info.push('->' + (dir === 'column' ? 'col' : 'row'));
        info.push(
          '->J:' +
            (cs.justifyContent || 'flex-start')
              .replace('flex-', '')
              .replace('space-', 'sp-')
        );
        info.push(
          '->A:' + (cs.alignItems || 'stretch').replace('flex-', '')
        );
      }

      if (isGridParent) {
        var cols = cs.gridTemplateColumns;
        var rows = cs.gridTemplateRows;
        if (cols && cols !== 'none') {
          var colCount = cols.split(' ').length;
          info.push('grid-cols:' + colCount);
        }
        if (rows && rows !== 'none') {
          var rowCount = rows.split(' ').length;
          info.push('grid-rows:' + rowCount);
        }
        if (cs.gap && cs.gap !== 'normal' && cs.gap !== '0px') {
          info.push('gap:' + cs.gap);
        }
      }
      if (isGridChild) {
        info.push('in-grid');
      }

      if (
        cs.textAlign &&
        cs.textAlign !== 'start' &&
        cs.textAlign !== 'left'
      ) {
        info.push('text:' + cs.textAlign);
      }

      if (cs.position && cs.position !== 'static') {
        info.push('pos:' + cs.position);
      }
      if (cs.zIndex && cs.zIndex !== 'auto') {
        info.push('z:' + cs.zIndex);
      }
      if (cs.overflow && cs.overflow !== 'visible') {
        info.push('ov:' + cs.overflow);
      }

      if (info.length > 0) {
        var l = lbl(
          info.join(' '),
          'position:absolute;top:-12px;right:0;font-size:8px;color:#4a9eff;' +
            'background:rgba(0,0,0,0.75);padding:1px 3px;z-index:10000;pointer-events:none;' +
            'line-height:1.2;font-family:monospace;white-space:nowrap;'
        );
        el.appendChild(l);
        layers[3].push(l);
      }

      // Alignment guide lines for flex children
      if (isFlexChild) {
        var dir = parentCs.flexDirection || 'row';
        var ai = parentCs.alignItems || 'stretch';
        var jc = parentCs.justifyContent || 'flex-start';

        if (ai === 'center') {
          var line = mk('div', 'pointer-events:none;z-index:9997;');
          if (dir === 'row' || dir === 'row-reverse') {
            var m = parentRect.top + parentRect.height / 2;
            line.style.cssText =
              'position:fixed;top:' + m + 'px;left:' + parentRect.left +
              'px;width:' + parentRect.width +
              'px;height:0;border-top:1px dotted rgba(74,158,255,0.5);pointer-events:none;z-index:9997;';
            line.setAttribute(DATA_ATTR, '1');
          } else {
            var m = parentRect.left + parentRect.width / 2;
            line.style.cssText =
              'position:fixed;top:' + parentRect.top + 'px;left:' + m +
              'px;width:0;height:' + parentRect.height +
              'px;border-left:1px dotted rgba(74,158,255,0.5);pointer-events:none;z-index:9997;';
            line.setAttribute(DATA_ATTR, '1');
          }
          document.body.appendChild(line);
          layers[3].push(line);
        }
        if (jc === 'center') {
          var line = mk('div', 'pointer-events:none;z-index:9997;');
          if (dir === 'column' || dir === 'column-reverse') {
            var m = parentRect.top + parentRect.height / 2;
            line.style.cssText =
              'position:fixed;top:' + m + 'px;left:' + parentRect.left +
              'px;width:' + parentRect.width +
              'px;height:0;border-top:1px dotted rgba(74,158,255,0.3);pointer-events:none;z-index:9997;';
            line.setAttribute(DATA_ATTR, '1');
          } else {
            var m = parentRect.left + parentRect.width / 2;
            line.style.cssText =
              'position:fixed;top:' + parentRect.top + 'px;left:' + m +
              'px;width:0;height:' + parentRect.height +
              'px;border-left:1px dotted rgba(74,158,255,0.3);pointer-events:none;z-index:9997;';
            line.setAttribute(DATA_ATTR, '1');
          }
          document.body.appendChild(line);
          layers[3].push(line);
        }
      }
    });
  }

  function buildLayer4(elements) {
    elements.forEach(function (el) {
      var rect = el.getBoundingClientRect();
      var w = Math.round(rect.width);
      var h = Math.round(rect.height);

      // Width measurement - continuous line with label CENTERED ABOVE
      var wWrap = mk(
        'div',
        'position:fixed;top:' + (rect.top - 16) + 'px;left:' + rect.left +
          'px;width:' + w + 'px;height:16px;pointer-events:none;z-index:10001;'
      );

      // Continuous line at the bottom of the wrapper
      var wLine = mk(
        'div',
        'position:absolute;bottom:0;left:0;right:0;height:0;border-top:1px solid #ff00ff;'
      );
      // Left end cap
      var wCapL = mk(
        'div',
        'position:absolute;bottom:0;left:0;width:1px;height:6px;background:#ff00ff;'
      );
      // Right end cap
      var wCapR = mk(
        'div',
        'position:absolute;bottom:0;right:0;width:1px;height:6px;background:#ff00ff;'
      );
      // Label centered above the line
      var wLabel = lbl(
        w + 'px',
        'position:absolute;bottom:2px;left:50%;transform:translateX(-50%);' +
          'font-size:8px;color:#ff00ff;font-family:monospace;white-space:nowrap;' +
          'background:rgba(0,0,0,0.7);line-height:1;padding:1px 3px;'
      );

      wWrap.appendChild(wLine);
      wWrap.appendChild(wCapL);
      wWrap.appendChild(wCapR);
      wWrap.appendChild(wLabel);
      document.body.appendChild(wWrap);
      layers[4].push(wWrap);

      // Height measurement
      var hWrap = mk(
        'div',
        'position:fixed;top:' + rect.top + 'px;left:' + (rect.right + 2) +
          'px;width:10px;height:' + h +
          'px;pointer-events:none;z-index:10001;display:flex;flex-direction:column;align-items:center;'
      );
      hWrap.appendChild(
        mk('div', 'height:1px;width:6px;background:#ff00ff;flex-shrink:0;')
      );
      hWrap.appendChild(
        mk('div', 'flex:1;width:0;border-left:1px solid #ff00ff;')
      );
      var hLabel = lbl(
        h + '',
        'font-size:8px;color:#ff00ff;font-family:monospace;white-space:nowrap;' +
          'background:rgba(0,0,0,0.7);line-height:1;flex-shrink:0;padding:1px 2px;'
      );
      hWrap.appendChild(hLabel);
      hWrap.appendChild(
        mk('div', 'flex:1;width:0;border-left:1px solid #ff00ff;')
      );
      hWrap.appendChild(
        mk('div', 'height:1px;width:6px;background:#ff00ff;flex-shrink:0;')
      );
      document.body.appendChild(hWrap);
      layers[4].push(hWrap);
    });
  }

  function buildLayer5(elements) {
    var processed = [];
    elements.forEach(function (el) {
      if (processed.indexOf(el) !== -1) return;
      var cs = getComputedStyle(el);
      var d = cs.display;
      var isFlex = d === 'flex' || d === 'inline-flex';
      var isGrid = d === 'grid' || d === 'inline-grid';
      if (!isFlex && !isGrid) return;

      var rowGap = parseFloat(cs.rowGap) || 0;
      var colGap = parseFloat(cs.columnGap) || 0;
      if (rowGap === 0 && colGap === 0) return;

      processed.push(el);

      // Gather visible children (skip blueprint overlays)
      var children = Array.from(el.children).filter(function (ch) {
        return !isBpEl(ch) && ch.offsetWidth > 0 && ch.offsetHeight > 0;
      });
      if (children.length < 2) {
        // Still show label even with < 2 children if gap is set
        if (rowGap > 0 || colGap > 0) {
          var parts = [];
          if (rowGap > 0 && colGap > 0 && rowGap === colGap) {
            parts.push('gap:' + Math.round(rowGap));
          } else {
            if (colGap > 0) parts.push('col-gap:' + Math.round(colGap));
            if (rowGap > 0) parts.push('row-gap:' + Math.round(rowGap));
          }
          var gapLabel = lbl(
            parts.join(' '),
            'position:absolute;bottom:-12px;right:0;font-size:8px;color:#00cc66;' +
              'background:rgba(0,0,0,0.75);padding:1px 3px;z-index:10000;pointer-events:none;' +
              'line-height:1.2;font-family:monospace;white-space:nowrap;'
          );
          el.appendChild(gapLabel);
          layers[5].push(gapLabel);
        }
        return;
      }

      var containerRect = el.getBoundingClientRect();
      var childRects = children.map(function (ch) {
        return ch.getBoundingClientRect();
      });

      if (isFlex) {
        var dir = cs.flexDirection || 'row';
        var isRow = dir === 'row' || dir === 'row-reverse';

        if (isRow && colGap > 0) {
          // Sort children left-to-right
          var sorted = childRects.slice().sort(function (a, b) { return a.left - b.left; });
          for (var i = 0; i < sorted.length - 1; i++) {
            var trailing = sorted[i].right;
            var leading = sorted[i + 1].left;
            var gapWidth = leading - trailing;
            if (gapWidth > 0) {
              var gapTop = Math.min(sorted[i].top, sorted[i + 1].top);
              var gapBottom = Math.max(sorted[i].bottom, sorted[i + 1].bottom);
              var strip = mk(
                'div',
                'position:fixed;top:' + gapTop + 'px;left:' + trailing +
                  'px;width:' + gapWidth + 'px;height:' + (gapBottom - gapTop) +
                  'px;background:rgba(0,204,102,0.18);border-left:1px dashed rgba(0,204,102,0.5);' +
                  'border-right:1px dashed rgba(0,204,102,0.5);pointer-events:none;z-index:9998;'
              );
              document.body.appendChild(strip);
              layers[5].push(strip);
            }
          }
        }

        if (!isRow && rowGap > 0) {
          // Sort children top-to-bottom
          var sorted = childRects.slice().sort(function (a, b) { return a.top - b.top; });
          for (var i = 0; i < sorted.length - 1; i++) {
            var trailing = sorted[i].bottom;
            var leading = sorted[i + 1].top;
            var gapHeight = leading - trailing;
            if (gapHeight > 0) {
              var gapLeft = Math.min(sorted[i].left, sorted[i + 1].left);
              var gapRight = Math.max(sorted[i].right, sorted[i + 1].right);
              var strip = mk(
                'div',
                'position:fixed;top:' + trailing + 'px;left:' + gapLeft +
                  'px;width:' + (gapRight - gapLeft) + 'px;height:' + gapHeight +
                  'px;background:rgba(0,204,102,0.18);border-top:1px dashed rgba(0,204,102,0.5);' +
                  'border-bottom:1px dashed rgba(0,204,102,0.5);pointer-events:none;z-index:9998;'
              );
              document.body.appendChild(strip);
              layers[5].push(strip);
            }
          }
        }
      }

      if (isGrid) {
        // For grid: draw gap regions between columns and rows
        // Collect unique edges from child rects
        if (colGap > 0) {
          // Gather all right edges and left edges, find gap slots between columns
          var rights = [];
          var lefts = [];
          childRects.forEach(function (r) {
            rights.push(r.right);
            lefts.push(r.left);
          });
          // Sort and deduplicate right edges
          rights.sort(function (a, b) { return a - b; });
          lefts.sort(function (a, b) { return a - b; });
          // Find pairs: right edge followed by a left edge with a gap
          var gapSlots = [];
          for (var ri = 0; ri < rights.length; ri++) {
            for (var li = 0; li < lefts.length; li++) {
              var gap = lefts[li] - rights[ri];
              if (gap > 1 && gap < colGap * 2) {
                // Check not already recorded (within 1px tolerance)
                var dup = false;
                for (var gi = 0; gi < gapSlots.length; gi++) {
                  if (Math.abs(gapSlots[gi].left - rights[ri]) < 1 && Math.abs(gapSlots[gi].width - gap) < 1) {
                    dup = true;
                    break;
                  }
                }
                if (!dup) {
                  gapSlots.push({ left: rights[ri], width: gap });
                }
              }
            }
          }
          gapSlots.forEach(function (slot) {
            var strip = mk(
              'div',
              'position:fixed;top:' + containerRect.top + 'px;left:' + slot.left +
                'px;width:' + slot.width + 'px;height:' + containerRect.height +
                'px;background:rgba(0,204,102,0.18);border-left:1px dashed rgba(0,204,102,0.5);' +
                'border-right:1px dashed rgba(0,204,102,0.5);pointer-events:none;z-index:9998;'
            );
            document.body.appendChild(strip);
            layers[5].push(strip);
          });
        }

        if (rowGap > 0) {
          var bottoms = [];
          var tops = [];
          childRects.forEach(function (r) {
            bottoms.push(r.bottom);
            tops.push(r.top);
          });
          bottoms.sort(function (a, b) { return a - b; });
          tops.sort(function (a, b) { return a - b; });
          var gapSlots = [];
          for (var bi = 0; bi < bottoms.length; bi++) {
            for (var ti = 0; ti < tops.length; ti++) {
              var gap = tops[ti] - bottoms[bi];
              if (gap > 1 && gap < rowGap * 2) {
                var dup = false;
                for (var gi = 0; gi < gapSlots.length; gi++) {
                  if (Math.abs(gapSlots[gi].top - bottoms[bi]) < 1 && Math.abs(gapSlots[gi].height - gap) < 1) {
                    dup = true;
                    break;
                  }
                }
                if (!dup) {
                  gapSlots.push({ top: bottoms[bi], height: gap });
                }
              }
            }
          }
          gapSlots.forEach(function (slot) {
            var strip = mk(
              'div',
              'position:fixed;top:' + slot.top + 'px;left:' + containerRect.left +
                'px;width:' + containerRect.width + 'px;height:' + slot.height +
                'px;background:rgba(0,204,102,0.18);border-top:1px dashed rgba(0,204,102,0.5);' +
                'border-bottom:1px dashed rgba(0,204,102,0.5);pointer-events:none;z-index:9998;'
            );
            document.body.appendChild(strip);
            layers[5].push(strip);
          });
        }
      }

      // Gap label on the container
      var parts = [];
      if (rowGap > 0 && colGap > 0 && rowGap === colGap) {
        parts.push('gap:' + Math.round(rowGap));
      } else {
        if (colGap > 0) parts.push('col-gap:' + Math.round(colGap));
        if (rowGap > 0) parts.push('row-gap:' + Math.round(rowGap));
      }
      var gapLabel = lbl(
        parts.join(' '),
        'position:absolute;bottom:-12px;right:0;font-size:8px;color:#00cc66;' +
          'background:rgba(0,0,0,0.75);padding:1px 3px;z-index:10000;pointer-events:none;' +
          'line-height:1.2;font-family:monospace;white-space:nowrap;'
      );
      el.appendChild(gapLabel);
      layers[5].push(gapLabel);
    });
  }

  // --- HUD ---

  function buildHud() {
    hud = mk(
      'div',
      'position:fixed;bottom:8px;left:8px;z-index:99999;font-family:monospace;font-size:10px;' +
        'color:#aaa;background:rgba(0,0,0,0.8);padding:6px 10px;border-radius:6px;' +
        'pointer-events:none;line-height:1.6;'
    );
    updateHud();
    document.body.appendChild(hud);
  }

  function updateHud() {
    if (!hud) return;
    var off = '<span style="color:#555"> OFF</span>';
    hud.innerHTML =
      '<span style="color:#ff4444">[1] Outlines' + (layerOn[1] ? '' : off) + '</span>  ' +
      '<span style="color:#ffdc00">[2] Padding' + (layerOn[2] ? '' : off) + '</span>  ' +
      '<span style="color:#4a9eff">[3] Align' + (layerOn[3] ? '' : off) + '</span>  ' +
      '<span style="color:#ff00ff">[4] Size' + (layerOn[4] ? '' : off) + '</span>  ' +
      '<span style="color:#00cc66">[5] Gaps' + (layerOn[5] ? '' : off) + '</span>  ' +
      '<span style="color:#aaa">[0] Labels' + (labelsOn ? '' : off) + '</span>  ' +
      '<span style="color:#888">[`] All</span>  ' +
      '<span style="color:#666">[Esc] Off</span>';
  }

  // --- Keyboard handler ---

  function onKeyDown(e) {
    var k = e.key;
    if (k >= '1' && k <= '5') {
      var n = parseInt(k);
      layerOn[n] = !layerOn[n];
      var vis = layerOn[n] ? '' : 'none';
      layers[n].forEach(function (el) {
        el.style.display = vis;
      });
      if (n === 1) {
        outlinedEls.forEach(function (el) {
          el.style.outline = layerOn[1] ? '1px solid red' : 'none';
        });
      }
      updateHud();
    }
    if (k === '0') {
      labelsOn = !labelsOn;
      document.querySelectorAll('.bp-label').forEach(function (el) {
        el.style.opacity = labelsOn ? '1' : '0';
      });
      updateHud();
    }
    if (k === '`') {
      if (savedState === null) {
        // Save current state and turn everything off
        savedState = {
          layerOn: { 1: layerOn[1], 2: layerOn[2], 3: layerOn[3], 4: layerOn[4], 5: layerOn[5] },
          labelsOn: labelsOn
        };
        layerOn = { 1: false, 2: false, 3: false, 4: false, 5: false };
        labelsOn = false;
        [1, 2, 3, 4, 5].forEach(function (n) {
          layers[n].forEach(function (el) {
            el.style.display = 'none';
          });
        });
        outlinedEls.forEach(function (el) {
          el.style.outline = 'none';
        });
        document.querySelectorAll('.bp-label').forEach(function (el) {
          el.style.opacity = '0';
        });
      } else {
        // Restore saved state
        layerOn = savedState.layerOn;
        labelsOn = savedState.labelsOn;
        savedState = null;
        [1, 2, 3, 4, 5].forEach(function (n) {
          var vis = layerOn[n] ? '' : 'none';
          layers[n].forEach(function (el) {
            el.style.display = vis;
          });
        });
        outlinedEls.forEach(function (el) {
          el.style.outline = layerOn[1] ? '1px solid red' : 'none';
        });
        document.querySelectorAll('.bp-label').forEach(function (el) {
          el.style.opacity = labelsOn ? '1' : '0';
        });
      }
      updateHud();
    }
    if (k === 'Escape') {
      deactivate();
    }
  }

  // --- Scroll / resize handler ---

  function onScrollResize() {
    if (!active) return;
    clearTimeout(scrollTimer);
    scrollTimer = setTimeout(function () {
      if (!active) return;
      var sel = currentOptions.selector || null;
      rebuildAll(sel);
    }, 150);
  }

  // --- Core operations ---

  function removeAllOverlays() {
    // Remove body-appended elements (layers 3 guide lines, layer 4 dimension wrappers, hud)
    [1, 2, 3, 4, 5].forEach(function (n) {
      layers[n].forEach(function (el) {
        if (el.parentNode) el.parentNode.removeChild(el);
      });
      layers[n] = [];
    });

    // Restore original outlines
    originalOutlines.forEach(function (item) {
      item.el.style.outline = item.outline;
    });
    originalOutlines = [];
    outlinedEls = [];

    // Restore original positions
    originalPositions.forEach(function (item) {
      item.el.style.position = item.pos;
    });
    originalPositions = [];

    // Remove HUD
    if (hud && hud.parentNode) {
      hud.parentNode.removeChild(hud);
    }
    hud = null;
  }

  function rebuildAll(selector) {
    removeAllOverlays();

    var elements = getTargetElements(selector);

    // Build layers respecting current on/off state
    buildLayer1(elements);
    buildLayer2(elements);
    buildLayer3(elements);
    buildLayer4(elements);
    buildLayer5(elements);

    // Apply current visibility state
    [1, 2, 3, 4, 5].forEach(function (n) {
      if (!layerOn[n]) {
        layers[n].forEach(function (el) {
          el.style.display = 'none';
        });
        if (n === 1) {
          outlinedEls.forEach(function (el) {
            el.style.outline = 'none';
          });
        }
      }
    });
    if (!labelsOn) {
      document.querySelectorAll('.bp-label').forEach(function (el) {
        el.style.opacity = '0';
      });
    }

    buildHud();
  }

  // --- Public API ---

  function activate(options) {
    if (active) deactivate();
    active = true;
    currentOptions = options || {};
    layerOn = { 1: true, 2: true, 3: true, 4: true, 5: true };
    labelsOn = true;
    savedState = null;

    var selector = currentOptions.selector || null;
    rebuildAll(selector);

    document.addEventListener('keydown', onKeyDown, true);
    window.addEventListener('scroll', onScrollResize, true);
    window.addEventListener('resize', onScrollResize, true);
  }

  function deactivate() {
    if (!active) return;
    active = false;
    removeAllOverlays();
    document.removeEventListener('keydown', onKeyDown, true);
    window.removeEventListener('scroll', onScrollResize, true);
    window.removeEventListener('resize', onScrollResize, true);
    clearTimeout(scrollTimer);
    currentOptions = {};
  }

  function toggle(options) {
    if (active) {
      deactivate();
    } else {
      activate(options);
    }
  }

  window.UIBlueprint = {
    activate: activate,
    deactivate: deactivate,
    toggle: toggle
  };
})();
