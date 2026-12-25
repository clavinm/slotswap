"use client";

import { Check, ChevronDown, ListFilter } from "lucide-react";
import { motion, useReducedMotion } from "framer-motion";
import { Select } from "radix-ui";
import { useEffect, useRef, useState, useSyncExternalStore } from "react";

type Option = { value: string; label: string };

export type PickerProps = {
  label: string;
  options: Option[];
  name?: string;
  defaultValue?: string;
  value?: string;
  onValueChange?: (value: string) => void;
  required?: boolean;
};

const noSubscription = () => () => {};

function makePickerModal(panel: HTMLDivElement | null) {
  if (!panel) return;
  // Select already hides other content from the accessibility tree. Keep its
  // portalled siblings out of sequential focus until this panel is removed.
  const siblings = Array.from(panel.ownerDocument.body.children).filter(
    (node): node is HTMLElement =>
      node instanceof HTMLElement && !node.contains(panel) && !node.inert,
  );
  for (const node of siblings) node.inert = true;
  return () => {
    for (const node of siblings) node.inert = false;
  };
}

export function Picker({
  label,
  options,
  name,
  defaultValue,
  value,
  onValueChange,
  required = false,
}: PickerProps) {
  const reduced = useReducedMotion();
  const [open, setOpen] = useState(false);
  const enhanced = useSyncExternalStore(
    noSubscription,
    () => true,
    () => false,
  );
  const [choice, setChoice] = useState<string>();
  const [invalid, setInvalid] = useState(false);
  const native = useRef<HTMLSelectElement>(null);
  const trigger = useRef<HTMLButtonElement>(null);
  const requested = value ?? choice ?? defaultValue;
  const selected = options.some((option) => option.value === requested)
    ? requested!
    : (options[0]?.value ?? "");
  const key = (v: string) => "choice:" + v;

  useEffect(() => {
    const form = native.current?.form;
    if (!form || value !== undefined) return;
    const reset = () => {
      setChoice(undefined);
      setInvalid(false);
    };
    form.addEventListener("reset", reset);
    return () => form.removeEventListener("reset", reset);
  }, [value]);

  function update(next: string) {
    if (value === undefined) setChoice(next);
    setInvalid(false);
    onValueChange?.(next);
  }

  return (
    <span className="picker-control" data-enhanced={enhanced}>
      {enhanced && (
        <Select.Root
          open={open}
          onOpenChange={setOpen}
          value={key(selected)}
          onValueChange={(next) => update(next.slice("choice:".length))}
        >
          <Select.Trigger
            ref={trigger}
            className="picker-trigger"
            aria-label={label}
            aria-required={required || undefined}
            aria-invalid={invalid || undefined}
          >
            <span className="picker-value">
              {options.find((option) => option.value === selected)?.label ||
                "Choose an option"}
            </span>
            <Select.Icon asChild>
              <motion.span
                className="picker-affordance"
                aria-hidden
                animate={{ rotate: open && !reduced ? -12 : 0 }}
                transition={{ duration: 0.16 }}
              >
                <ListFilter size={15} />
              </motion.span>
            </Select.Icon>
          </Select.Trigger>
          <Select.Portal>
            <Select.Content
              ref={makePickerModal}
              position="popper"
              sideOffset={6}
              collisionPadding={10}
              className="choice-panel picker-panel"
            >
              <Select.ScrollUpButton className="picker-scroll picker-scroll-up">
                <ChevronDown size={15} aria-hidden />
              </Select.ScrollUpButton>
              <Select.Viewport className="picker-options">
                <motion.div
                  initial={reduced ? false : { opacity: 0, y: -3 }}
                  animate={{ opacity: 1, y: 0 }}
                  transition={{ duration: 0.16 }}
                >
                  {options.map(({ value: optionValue, label: optionLabel }) => (
                    <Select.Item
                      className="choice-row"
                      value={key(optionValue)}
                      key={optionValue}
                    >
                      <Select.ItemText>{optionLabel}</Select.ItemText>
                      <Select.ItemIndicator>
                        <Check size={16} aria-hidden />
                      </Select.ItemIndicator>
                    </Select.Item>
                  ))}
                </motion.div>
              </Select.Viewport>
              <Select.ScrollDownButton className="picker-scroll">
                <ChevronDown size={15} aria-hidden />
              </Select.ScrollDownButton>
            </Select.Content>
          </Select.Portal>
        </Select.Root>
      )}
      {/* The native control preserves the original submitted values and required-field validation. */}
      <select
        ref={native}
        name={name}
        required={required}
        aria-label={enhanced ? undefined : label}
        aria-hidden={enhanced || undefined}
        tabIndex={enhanced ? -1 : undefined}
        value={selected}
        onChange={(event) => update(event.target.value)}
        onInvalid={(event) => {
          if (!enhanced) return;
          event.preventDefault();
          setInvalid(true);
          trigger.current?.focus();
        }}
      >
        {options.map((option) => (
          <option value={option.value} key={option.value}>
            {option.label}
          </option>
        ))}
      </select>
      {invalid && (
        <small className="picker-error" role="alert">
          Choose an option.
        </small>
      )}
    </span>
  );
}
