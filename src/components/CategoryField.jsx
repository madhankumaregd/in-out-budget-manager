import { useState, useRef, useEffect } from "react";
import { Plus, Pencil, Check, X, ChevronDown, SlidersHorizontal } from "lucide-react";
import { useAuth } from "../contexts/AuthContext";
import {
  ALL_CATEGORIES,
  getCategories,
  addCustomCategory,
  renameCategory,
} from "../firebase/firestoreService";
import toast from "react-hot-toast";

const CategoryField = ({
  type,
  value,
  onChange,
  onCategoriesSynced,
  required = true,
}) => {
  const { currentUser, userProfile, refreshUserProfile } = useAuth();
  const categories = getCategories(userProfile);
  const defaults = ALL_CATEGORIES;

  const [isDropdownOpen, setIsDropdownOpen] = useState(false);
  const [isManagerOpen, setIsManagerOpen] = useState(false);
  const [newCat, setNewCat] = useState("");
  const [editingCat, setEditingCat] = useState(null);
  const [editValue, setEditValue] = useState("");
  const [busy, setBusy] = useState(false);
  const containerRef = useRef(null);

  useEffect(() => {
    const handleOutside = (e) => {
      if (containerRef.current && !containerRef.current.contains(e.target)) {
        setIsDropdownOpen(false);
      }
    };
    document.addEventListener("mousedown", handleOutside);
    return () => document.removeEventListener("mousedown", handleOutside);
  }, []);

  const handleAdd = async () => {
    const trimmed = newCat.trim();
    if (!trimmed) {
      toast.error("Please enter a category name");
      return;
    }
    const existing = categories.find(
      (c) => c.toLowerCase() === trimmed.toLowerCase()
    );
    if (existing) {
      onChange(existing);
      setNewCat("");
      setIsManagerOpen(false);
      return;
    }
    if (!currentUser) return;
    setBusy(true);
    try {
      const added = await addCustomCategory(currentUser.uid, trimmed, type);
      await refreshUserProfile();
      onChange(added);
      setNewCat("");
      setIsManagerOpen(false);
      toast.success(`Added category "${added}"`);
    } catch (err) {
      toast.error(err.message || "Failed to add category");
    } finally {
      setBusy(false);
    }
  };

  const handleSaveRename = async (oldName) => {
    const cleanNew = editValue.trim();
    if (!cleanNew) {
      toast.error("Category name cannot be empty");
      return;
    }
    if (cleanNew === oldName) {
      setEditingCat(null);
      return;
    }
    if (!currentUser) return;
    setBusy(true);
    try {
      const updatedCount = await renameCategory(
        currentUser.uid,
        type,
        oldName,
        cleanNew
      );
      await refreshUserProfile();
      if (value === oldName) {
        onChange(cleanNew);
      }
      if (onCategoriesSynced) {
        onCategoriesSynced(oldName, cleanNew);
      }
      setEditingCat(null);
      toast.success(
        updatedCount > 0
          ? `Renamed "${oldName}" to "${cleanNew}" (${updatedCount} transaction${updatedCount === 1 ? "" : "s"} updated)`
          : `Renamed "${oldName}" to "${cleanNew}"`
      );
    } catch (err) {
      toast.error(err.message || "Failed to rename category");
    } finally {
      setBusy(false);
    }
  };

  const allOptions =
    value && value !== "Transfer" && !categories.includes(value)
      ? [...categories, value]
      : categories;

  return (
    <div ref={containerRef} className="relative">
      <div className="flex gap-2 items-center">
        <div className="relative flex-1">
          <button
            type="button"
            onClick={() => setIsDropdownOpen((prev) => !prev)}
            className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-left flex items-center justify-between focus:outline-none focus:ring-2 focus:ring-blue-500"
          >
            <span
              className={
                value
                  ? "text-slate-900 dark:text-slate-100"
                  : "text-slate-400"
              }
            >
              {value || "Select category"}
            </span>
            <ChevronDown
              className={`w-4 h-4 text-slate-500 transition-transform ${
                isDropdownOpen ? "rotate-180 text-blue-600 dark:text-blue-400" : ""
              }`}
            />
          </button>

          {isDropdownOpen && (
            <div className="absolute left-0 right-0 top-full mt-1 bg-white dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl shadow-lg z-50 max-h-56 overflow-y-auto py-1">
              {allOptions.map((cat) => (
                <button
                  key={cat}
                  type="button"
                  onClick={() => {
                    onChange(cat);
                    setIsDropdownOpen(false);
                  }}
                  className={`w-full px-3.5 py-2 text-left text-sm flex items-center justify-between hover:bg-blue-50 dark:hover:bg-blue-500/15 transition ${
                    value === cat
                      ? "bg-blue-50 dark:bg-blue-500/20 text-blue-700 dark:text-blue-400 font-semibold"
                      : "text-slate-700 dark:text-slate-200"
                  }`}
                >
                  <span>{cat}</span>
                  {value === cat && (
                    <Check className="w-4 h-4 text-blue-600 dark:text-blue-400" />
                  )}
                </button>
              ))}
              <button
                type="button"
                onClick={() => {
                  setIsDropdownOpen(false);
                  setIsManagerOpen(true);
                }}
                className="w-full px-3.5 py-2 text-left text-sm font-semibold text-blue-600 dark:text-blue-400 hover:bg-blue-50 dark:hover:bg-blue-500/15 border-t border-slate-100 dark:border-[#272E3A] flex items-center gap-2"
              >
                <SlidersHorizontal className="w-3.5 h-3.5" />
                Add / Edit Categories...
              </button>
            </div>
          )}

          {required && (
            <input
              tabIndex={-1}
              autoComplete="off"
              value={value || ""}
              onChange={() => {}}
              required
              className="sr-only"
            />
          )}
        </div>

        <button
          type="button"
          onClick={() => setIsManagerOpen(true)}
          className="p-2.5 bg-slate-50 dark:bg-[#1E2530] hover:bg-blue-50 dark:hover:bg-blue-500/15 border border-slate-200 dark:border-[#333D4D] hover:border-blue-300 text-blue-600 dark:text-blue-400 rounded-xl transition shrink-0"
          title="Add or Edit Categories"
        >
          <Plus className="w-5 h-5" />
        </button>
      </div>

      {isManagerOpen && (
        <div
          className="fixed inset-0 bg-black/50 backdrop-blur-xs flex items-center justify-center z-60 p-4"
          onClick={() => setIsManagerOpen(false)}
        >
          <div
            className="bg-white dark:bg-[#161B22] rounded-2xl max-w-sm w-full p-5 shadow-2xl border border-slate-200 dark:border-[#272E3A]"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between pb-3 mb-3 border-b border-slate-100 dark:border-[#272E3A]">
              <h3 className="text-base font-bold text-slate-900 dark:text-slate-100">
                Categories
              </h3>
              <button
                type="button"
                onClick={() => setIsManagerOpen(false)}
                className="p-1 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 rounded-lg"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            <p className="text-xs text-slate-500 dark:text-slate-400 mb-3">
              Add a new category or click edit on an existing one to rename it across all transactions.
            </p>

            <div className="flex gap-2 mb-4">
              <input
                type="text"
                value={newCat}
                onChange={(e) => setNewCat(e.target.value)}
                onKeyDown={(e) => {
                  if (e.key === "Enter") {
                    e.preventDefault();
                    handleAdd();
                  }
                }}
                placeholder="Add new category..."
                className="flex-1 px-3 py-2 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
              />
              <button
                type="button"
                disabled={busy}
                onClick={handleAdd}
                className="px-3.5 py-2 bg-blue-600 hover:bg-blue-700 text-white text-sm font-semibold rounded-xl disabled:opacity-50"
              >
                Add
              </button>
            </div>

            <div className="text-[11px] font-bold uppercase tracking-wider text-slate-400 mb-2">
              Existing Categories
            </div>
            <div className="max-h-56 overflow-y-auto divide-y divide-slate-100 dark:divide-[#272E3A]">
              {allOptions.map((cat) => {
                const isEditing = editingCat === cat;
                const isCustom = !defaults.includes(cat);
                return (
                  <div key={cat} className="py-1.5 flex items-center gap-2">
                    {isEditing ? (
                      <>
                        <input
                          type="text"
                          autoFocus
                          value={editValue}
                          onChange={(e) => setEditValue(e.target.value)}
                          onKeyDown={(e) => {
                            if (e.key === "Enter") {
                              e.preventDefault();
                              handleSaveRename(cat);
                            }
                          }}
                          className="flex-1 px-2.5 py-1.5 bg-slate-50 dark:bg-[#1E2530] border border-blue-400 rounded-lg text-sm text-slate-900 dark:text-slate-100 focus:outline-none"
                        />
                        <button
                          type="button"
                          disabled={busy}
                          onClick={() => handleSaveRename(cat)}
                          className="p-1.5 text-emerald-600 dark:text-emerald-400 hover:bg-emerald-50 dark:hover:bg-emerald-500/10 rounded-lg"
                          title="Save"
                        >
                          <Check className="w-4 h-4" />
                        </button>
                        <button
                          type="button"
                          disabled={busy}
                          onClick={() => setEditingCat(null)}
                          className="p-1.5 text-slate-400 hover:bg-slate-100 dark:hover:bg-white/10 rounded-lg"
                          title="Cancel"
                        >
                          <X className="w-4 h-4" />
                        </button>
                      </>
                    ) : (
                      <>
                        <button
                          type="button"
                          onClick={() => {
                            onChange(cat);
                            setIsManagerOpen(false);
                          }}
                          className="flex-1 text-left text-sm text-slate-800 dark:text-slate-200 hover:text-blue-600 dark:hover:text-blue-400 flex items-center gap-2 py-1"
                        >
                          <span>{cat}</span>
                          {isCustom && (
                            <span className="text-[10px] font-semibold px-1.5 py-0.5 rounded bg-blue-50 dark:bg-blue-500/15 text-blue-600 dark:text-blue-400">
                              Custom
                            </span>
                          )}
                        </button>
                        <button
                          type="button"
                          onClick={() => {
                            setEditingCat(cat);
                            setEditValue(cat);
                          }}
                          className="p-1.5 text-blue-600 dark:text-blue-400 hover:bg-blue-50 dark:hover:bg-blue-500/10 rounded-lg"
                          title={`Edit ${cat}`}
                        >
                          <Pencil className="w-3.5 h-3.5" />
                        </button>
                      </>
                    )}
                  </div>
                );
              })}
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

export default CategoryField;
