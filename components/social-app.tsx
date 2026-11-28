'use client';
import Link from 'next/link';
import dynamic from 'next/dynamic';
import { useRouter } from 'next/navigation';
import { startTransition, useCallback, useEffect, useRef, useState } from 'react';
import {
  Home,
  Search,
  Clapperboard,
  MessageCircle,
  Bell,
  UserRound,
  Settings,
  Plus,
  ArrowUpRight,
  ChevronRight,
  LockKeyhole,
  RefreshCw,
  X,
  ShieldCheck,
  LogOut,
  Download,
  Trash2,
  Users,
  Check,
  Ban,
  Bookmark,
  CircleUserRound,
  CalendarDays,
  Handshake,
  UsersRound,
} from 'lucide-react';
import type { Action, Snapshot, Post, Profile } from '@/lib/core/types';
import { LIMITS, isActive, hashtags, relativeTime, banDuration } from '@/lib/core/rules';
import { Avatar, Empty, LoadingShell, Modal } from './primitives';
import { AuthScreen } from './auth-screen';
import { PostCard } from './post-card';
import { useLanguage } from './language-provider';
import { actionErrorMessage } from '@/lib/client/action-feedback';

const ChatConversation = dynamic(() =>
  import('./chat-conversation').then((module) => module.ChatConversation),
);
const StoryPlayer = dynamic(() => import('./story-player').then((module) => module.StoryPlayer));
const Composer = dynamic(() => import('./composer').then((module) => module.Composer));
const RemotePostCard = dynamic(() =>
  import('./remote-post-card').then((module) => module.RemotePostCard),
);
const NotesReview = dynamic(() => import('./community-notes').then((module) => module.NotesReview));
const SecuritySettings = dynamic(() =>
  import('./security-settings').then((module) => module.SecuritySettings),
);
const ThemeSettings = dynamic(() =>
  import('./theme-settings').then((module) => module.ThemeSettings),
);
const LanguageSettings = dynamic(() =>
  import('./language-settings').then((module) => module.LanguageSettings),
);
const WelcomeOnboarding = dynamic(() =>
  import('./welcome-onboarding').then((module) => module.WelcomeOnboarding),
);
const GroupChatPanel = dynamic(() =>
  import('./group-chat-panel').then((module) => module.GroupChatPanel),
);
const CirclePanel = dynamic(() => import('./circle-panel').then((module) => module.CirclePanel));
const EventsPanel = dynamic(() => import('./events-panel').then((module) => module.EventsPanel));
const DigestPanel = dynamic(() => import('./digest-panel').then((module) => module.DigestPanel));
const CollaborationPanel = dynamic(() =>
  import('./collaboration-panel').then((module) => module.CollaborationPanel),
);

type View =
  | 'home'
  | 'search'
  | 'reels'
  | 'messages'
  | 'circles'
  | 'events'
  | 'collaborations'
  | 'notifications'
  | 'post'
  | 'profile'
  | 'settings'
  | 'moderation';
const navigation = [
  { id: 'home', label: 'Home', icon: Home },
  { id: 'search', label: 'Esplora', icon: Search },
  { id: 'reels', label: 'Reel', icon: Clapperboard },
  { id: 'messages', label: 'Messaggi', icon: MessageCircle },
] as const;
const auditLabels = {
  report_dismissed: 'Segnalazione archiviata',
  post_removed: 'Post rimosso',
  note_approved: 'Nota approvata',
  note_rejected: 'Nota respinta',
  account_suspended: 'Account sospeso',
  account_restored: 'Account ripristinato',
  remote_report_dismissed: 'Segnalazione federata archiviata',
  remote_object_hidden: 'Contenuto federato nascosto',
  instance_blocked: 'Istanza federata bloccata',
  instance_unblocked: 'Istanza federata sbloccata',
} as const;
const auditTargetLabels = {
  report: 'segnalazione',
  post: 'post',
  community_note: 'nota',
  account: 'account',
  remote_report: 'segnalazione federata',
  instance: 'istanza federata',
} as const;
function download(value: unknown, name: string) {
  const url = URL.createObjectURL(
    new Blob([JSON.stringify(value, null, 2)], { type: 'application/json' }),
  );
  const a = document.createElement('a');
  a.href = url;
  a.download = name;
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
async function request(path: string, body?: unknown) {
  const fallback = path.startsWith('bootstrap')
    ? 'Home non caricata. Controlla la connessione e riprova.'
    : path.startsWith('search')
      ? 'Ricerca non aggiornata. Controlla la connessione e riprova.'
      : path.startsWith('saved')
        ? 'Post salvati non caricati. Controlla la connessione e riprova.'
        : path.startsWith('posts')
          ? 'Post precedenti non caricati. Controlla la connessione e riprova.'
          : path.startsWith('messages')
            ? 'Messaggi non caricati. Riapri la conversazione e riprova.'
            : path === 'export'
              ? 'Dati non esportati. Controlla la connessione e riprova.'
              : path === 'auth/logout'
                ? 'Uscita non completata. Controlla la connessione e riprova.'
                : path === 'account/delete'
                  ? 'Account non eliminato. Controlla la connessione e riprova.'
                  : 'Operazione non riuscita.';
  let response: Response;
  try {
    response = await fetch(
      `/api/${path}`,
      body === undefined
        ? { cache: 'no-store' }
        : {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(body),
          },
    );
  } catch {
    throw new Error(fallback);
  }
  const value = await response.json().catch(() => ({}));
  if (!response.ok)
    throw Object.assign(new Error(value.error ?? fallback), {
      status: response.status,
    });
  return value;
}

export function SocialApp({ demo, configured }: { demo: boolean; configured: boolean }) {
  const language = useLanguage();
  const router = useRouter();
  const [state, setState] = useState<Snapshot | null>(null);
  const [loading, setLoading] = useState(configured);
  const [view, setView] = useState<View>('home');
  const [profileId, setProfileId] = useState<string | null>(null);
  const [profileTab, setProfileTab] = useState<'posts' | 'saved'>('posts');
  const [profileConnections, setProfileConnections] = useState<{
    followers: Profile[];
    following: Profile[];
    visibility: 'everyone' | 'nobody' | 'preview';
  } | null>(null);
  const [query, setQuery] = useState('');
  const [composer, setComposer] = useState<Post['kind'] | null>(null);
  const [story, setStory] = useState<Post | null>(null);
  const [conversation, setConversation] = useState<string | null>(null);
  const [focusedPostId, setFocusedPostId] = useState<string | null>(null);
  const [messageMode, setMessageMode] = useState<'people' | 'groups' | 'activities'>('people');
  const [activityMode, setActivityMode] = useState<'channels' | 'events' | 'collaborations'>(
    'channels',
  );
  const [notice, setNotice] = useState('');
  const [busy, setBusy] = useState(false);
  const [deleteOpen, setDeleteOpen] = useState(false);
  const [accountDecision, setAccountDecision] = useState<{
    id: string;
    disabled: boolean;
  } | null>(null);
  const [instanceDecision, setInstanceDecision] = useState<string | null>(null);
  const [clock, setClock] = useState(0);
  const locked = useRef(false);
  const lastActionError = useRef('');
  const overviewPending = useRef(false);
  const stateRevision = useRef(0);
  const fullSnapshotLoaded = useRef(demo);
  const navigationRevision = useRef(0);
  const currentUserId = state?.me.id;
  const refresh = useCallback(async () => {
    const revision = ++stateRevision.current;
    try {
      const next = demo
        ? await import('@/lib/client/demo').then((module) => module.loadDemo())
        : await request('bootstrap');
      if (!demo) {
        const local = await import('@/lib/client/chat-store').then((module) =>
          module.localMessages(next.me.id),
        );
        next.messages = [...new Map([...local, ...next.messages].map((m) => [m.id, m])).values()];
      }
      if (revision === stateRevision.current) {
        setState(next);
        fullSnapshotLoaded.current = true;
      }
    } catch (error) {
      if (revision !== stateRevision.current) return;
      if ((error as { status?: number }).status === 401) setState(null);
      else
        setNotice(
          error instanceof Error
            ? error.message
            : 'Home non caricata. Controlla la connessione e riprova.',
        );
    } finally {
      setLoading(false);
    }
  }, [demo]);
  useEffect(() => {
    if (!configured) return;
    let cancelled = false;
    const pending = demo
      ? import('@/lib/client/demo').then((module) => module.loadDemo())
      : request('bootstrap?home=1');
    pending
      .then((next) => {
        if (!cancelled) {
          setState(next);
          setClock(Date.now());
        }
      })
      .catch((error) => {
        if (!cancelled && error.status !== 401) setNotice(error.message);
      })
      .finally(() => {
        if (!cancelled) setLoading(false);
      });
    return () => {
      cancelled = true;
    };
  }, [configured, demo]);
  useEffect(() => {
    let cancelled = false;
    const refreshOverview = async () => {
      if (!currentUserId || overviewPending.current || locked.current) return;
      overviewPending.current = true;
      const userId = currentUserId;
      const revision = stateRevision.current;
      try {
        const [overview, store] = await Promise.all([
          request('messages/overview'),
          import('@/lib/client/chat-store'),
        ]);
        const local = await store.localMessages(userId);
        if (!cancelled && revision === stateRevision.current)
          setState((current) =>
            current?.me.id === userId
              ? {
                  ...current,
                  messages: [
                    ...new Map([...local, ...overview.messages].map((m) => [m.id, m])).values(),
                  ] as Snapshot['messages'],
                  shares: overview.shares,
                }
              : current,
          );
      } catch (error) {
        if (!cancelled && revision === stateRevision.current) {
          if ((error as { status?: number }).status === 401) setState(null);
          else setNotice(error instanceof Error ? error.message : 'Messaggi non aggiornati.');
        }
      } finally {
        overviewPending.current = false;
      }
    };
    const timer = setInterval(() => {
      setClock(Date.now());
      if (document.visibilityState !== 'visible' || locked.current) return;
      if (demo) void refresh();
      else if (view === 'messages' && !conversation) void refreshOverview();
    }, 30000);
    const onVisibilityChange = () => {
      if (!demo && view === 'messages' && !conversation && document.visibilityState === 'visible')
        void refreshOverview();
    };
    document.addEventListener('visibilitychange', onVisibilityChange);
    return () => {
      cancelled = true;
      clearInterval(timer);
      document.removeEventListener('visibilitychange', onVisibilityChange);
    };
  }, [view, conversation, demo, refresh, currentUserId]);
  useEffect(() => {
    if (demo || view !== 'messages' || !state?.me.id) return;
    Promise.all([
      import('@/lib/client/chat-store'),
      import('@/lib/client/chat-session'),
      import('@/lib/crypto/chat'),
    ])
      .then(async ([store, session, crypto]) => {
        const device = await store.deviceFor(state.me.id);
        return session.chatRequest('device', crypto.publicDevice(device));
      })
      .catch((error) => setNotice(error.message));
  }, [demo, view, state?.me.id]);
  useEffect(() => {
    if (demo || view !== 'search') return;
    let cancelled = false;
    const timer = setTimeout(() => {
      request(`search?q=${encodeURIComponent(query.slice(0, 100))}`)
        .then((posts) => {
          if (!cancelled)
            setState((s) =>
              s
                ? {
                    ...s,
                    posts: [...new Map([...s.posts, ...posts].map((p) => [p.id, p])).values()].sort(
                      (a, b) => b.created_at.localeCompare(a.created_at),
                    ),
                  }
                : s,
            );
        })
        .catch((e) => {
          if (!cancelled) setNotice(e.message);
        });
    }, 350);
    return () => {
      cancelled = true;
      clearTimeout(timer);
    };
  }, [demo, query, view]);
  useEffect(() => {
    if (demo || view !== 'profile' || !currentUserId) return;
    const targetId = profileId ?? currentUserId;
    let cancelled = false;
    request(`profile/connections?id=${encodeURIComponent(targetId)}`)
      .then((connections) => {
        if (!cancelled) setProfileConnections(connections);
      })
      .catch((error) => {
        if (!cancelled)
          setNotice(error instanceof Error ? error.message : 'Collegamenti non caricati.');
      });
    return () => {
      cancelled = true;
    };
  }, [demo, profileId, currentUserId, state?.follows, view]);
  async function act(action: Action) {
    const immediate = action.type === 'like' || action.type === 'view-story';
    if (!state || locked.current) return false;
    stateRevision.current++;
    if (!immediate) {
      locked.current = true;
      setBusy(true);
    }
    lastActionError.current = '';
    const optimisticLikeWasPresent =
      action.type === 'like' &&
      state.likes.some((like) => like.user_id === state.me.id && like.post_id === action.post_id);
    const optimisticStoryAdded =
      action.type === 'view-story' &&
      !(state.storyViews ?? []).some(
        (view) => view.viewer_id === state.me.id && view.story_id === action.story_id,
      );
    if (!demo && action.type === 'like') {
      startTransition(() => {
        setState((current) =>
          current
            ? {
                ...current,
                likes: optimisticLikeWasPresent
                  ? current.likes.filter(
                      (like) =>
                        !(like.user_id === current.me.id && like.post_id === action.post_id),
                    )
                  : [...current.likes, { user_id: current.me.id, post_id: action.post_id }],
              }
            : current,
        );
      });
    }
    if (!demo && action.type === 'view-story' && optimisticStoryAdded) {
      setState((current) =>
        current
          ? {
              ...current,
              storyViews: [
                ...(current.storyViews ?? []),
                {
                  story_id: action.story_id,
                  viewer_id: current.me.id,
                  viewed_at: new Date().toISOString(),
                },
              ],
            }
          : current,
      );
    }
    try {
      const homeOnly = !demo && !fullSnapshotLoaded.current;
      const compactAction = ['bookmark', 'read-notifications'].includes(action.type);
      const parameters = new URLSearchParams();
      if (homeOnly) parameters.set('home', '1');
      if (compactAction) parameters.set('compact', '1');
      const next = demo
        ? await import('@/lib/client/demo').then((module) => module.mutateDemo(action))
        : await request(`action${parameters.size ? `?${parameters}` : ''}`, action);
      if (immediate && !demo) {
        // The compact endpoint has already been reflected optimistically.
      } else if (action.type === 'bookmark' && !demo) {
        setState((current) =>
          current ? { ...current, bookmarks: next.bookmarks, saved: next.saved } : current,
        );
      } else if (action.type === 'read-notifications' && !demo) {
        setState((current) =>
          current
            ? {
                ...current,
                notifications: current.notifications.map((notification) => ({
                  ...notification,
                  read: true,
                })),
              }
            : current,
        );
      } else if (action.type === 'share' && !demo) {
        setState((current) =>
          current
            ? {
                ...current,
                shares: [
                  ...(current.shares ?? []),
                  {
                    id: crypto.randomUUID(),
                    user_id: current.me.id,
                    target_type: action.target_type,
                    target_id: action.target_id,
                    destination_type: action.destination_type,
                    destination_id: action.destination_id,
                    note: action.note,
                    created_at: new Date().toISOString(),
                  },
                ],
              }
            : current,
        );
      } else {
        setState(next);
        fullSnapshotLoaded.current = !homeOnly;
      }
      setNotice(
        action.type === 'bookmark'
          ? action.saved
            ? 'Post salvato. Lo trovi nel tuo profilo, solo per te.'
            : 'Post rimosso dai salvati.'
          : action.type === 'post'
            ? 'Pubblicato.'
            : action.type === 'propose-note'
              ? 'Nota inviata alla revisione.'
              : action.type === 'review-note'
                ? 'Decisione salvata.'
                : action.type === 'report'
                  ? 'Segnalazione inviata.'
                  : action.type === 'share'
                    ? 'Post condiviso.'
                    : action.type === 'report-remote'
                      ? 'Segnalazione inviata. Il contenuto resta visibile finché non viene esaminato.'
                      : action.type === 'moderate-instance'
                        ? action.blocked
                          ? 'Istanza federata bloccata.'
                          : 'Istanza federata sbloccata.'
                        : action.type === 'moderate-account'
                          ? action.disabled
                            ? 'Account sospeso.'
                            : 'Account ripristinato.'
                          : action.type === 'profile'
                            ? 'Profilo aggiornato.'
                            : action.type === 'federation'
                              ? action.enabled
                                ? 'Federazione attivata.'
                                : 'Federazione disattivata.'
                              : '',
      );
      return true;
    } catch (error) {
      if (!demo && action.type === 'like') {
        setState((current) =>
          current
            ? {
                ...current,
                likes: optimisticLikeWasPresent
                  ? [
                      ...current.likes.filter(
                        (like) =>
                          !(like.user_id === current.me.id && like.post_id === action.post_id),
                      ),
                      { user_id: current.me.id, post_id: action.post_id },
                    ]
                  : current.likes.filter(
                      (like) =>
                        !(like.user_id === current.me.id && like.post_id === action.post_id),
                    ),
              }
            : current,
        );
      }
      if (!demo && action.type === 'view-story' && optimisticStoryAdded) {
        setState((current) =>
          current
            ? {
                ...current,
                storyViews: (current.storyViews ?? []).filter(
                  (view) =>
                    !(view.viewer_id === current.me.id && view.story_id === action.story_id),
                ),
              }
            : current,
        );
      }
      const message = actionErrorMessage(action, error);
      lastActionError.current = message;
      setNotice(message);
      return false;
    } finally {
      if (!immediate) {
        locked.current = false;
        setBusy(false);
      }
    }
  }
  async function navigate(next: View, id?: string) {
    if (locked.current && next !== 'home') return;
    const navigation = ++navigationRevision.current;
    if (!demo && next !== 'home' && !fullSnapshotLoaded.current) {
      if (locked.current || !currentUserId) return;
      locked.current = true;
      setBusy(true);
      setNotice('Caricamento della sezione…');
      const revision = stateRevision.current;
      try {
        const [snapshot, store] = await Promise.all([
          request('bootstrap'),
          import('@/lib/client/chat-store'),
        ]);
        const local = await store.localMessages(currentUserId);
        if (
          revision !== stateRevision.current ||
          snapshot.me.id !== currentUserId ||
          navigation !== navigationRevision.current
        )
          return;
        snapshot.messages = [
          ...new Map([...local, ...snapshot.messages].map((m) => [m.id, m])).values(),
        ];
        setState(snapshot);
        fullSnapshotLoaded.current = true;
      } catch (error) {
        if ((error as { status?: number }).status === 401) setState(null);
        else setNotice(error instanceof Error ? error.message : 'Sezione non caricata. Riprova.');
        return;
      } finally {
        locked.current = false;
        setBusy(false);
      }
    }
    setView(next);
    if (next !== 'post') setFocusedPostId(null);
    setProfileId(id ?? null);
    setProfileTab('posts');
    setNotice('');
    window.scrollTo({ top: 0, behavior: 'instant' });
  }
  function openSharedPost(post: Post) {
    setState((current) =>
      current && !current.posts.some((item) => item.id === post.id)
        ? { ...current, posts: [post, ...current.posts] }
        : current,
    );
    setFocusedPostId(post.id);
    setView('post');
    setNotice('');
    window.scrollTo({ top: 0, behavior: 'instant' });
  }
  function search(tag: string) {
    setQuery(tag);
    navigate('search');
  }
  if (loading) return <LoadingShell />;
  if (!state)
    return (
      <>
        <AuthScreen configured={configured} onLogin={refresh} />
        {notice && (
          <div className="toast" role="alert">
            {notice}
            <button onClick={() => setNotice('')} aria-label="Chiudi avviso">
              <X size={17} />
            </button>
          </div>
        )}
      </>
    );
  const me = state.me;
  const profiles = state.profiles.filter((p) => !state.blocks.some((b) => b.blocked_id === p.id));
  const visiblePosts = state.posts.filter(
    (p) => isActive(p, clock) && !state.blocks.some((b) => b.blocked_id === p.author_id),
  );
  const circlePostIds = new Set((state.circlePosts ?? []).map((link) => link.post_id));
  const regularPosts = visiblePosts.filter((post) => !circlePostIds.has(post.id));
  const followed = new Set(
    state.follows.filter((f) => f.follower_id === me.id && f.accepted).map((f) => f.following_id),
  );
  const unread = state.notifications.filter((n) => !n.read).length;
  const stories = visiblePosts.filter(
    (p) => p.kind === 'story' && (followed.has(p.author_id) || p.author_id === me.id),
  );
  const viewedStoryIds = new Set(
    (state.storyViews ?? [])
      .filter((item) => item.viewer_id === me.id)
      .map((item) => item.story_id),
  );
  const storyProfiles = profiles
    .filter((profile) => stories.some((item) => item.author_id === profile.id))
    .map((profile, position) => ({
      profile,
      position,
      viewed:
        profile.id !== me.id &&
        stories
          .filter((item) => item.author_id === profile.id)
          .every((item) => viewedStoryIds.has(item.id)),
    }))
    .sort((a, b) => Number(a.viewed) - Number(b.viewed) || a.position - b.position);
  const firstStoryFor = (authorId: string) => {
    const authorStories = stories
      .filter((item) => item.author_id === authorId)
      .sort((a, b) => a.created_at.localeCompare(b.created_at));
    return authorStories.find((item) => !viewedStoryIds.has(item.id)) ?? authorStories[0];
  };
  const focusProfile = profiles.find((p) => p.id === (profileId ?? me.id));
  const visibleProfileConnections = (() => {
    if (!demo || !focusProfile) return profileConnections;
    const visibility =
      focusProfile.id === me.id ? 'everyone' : (focusProfile.connections_visibility ?? 'everyone');
    const followers = state.follows
      .filter((follow) => follow.following_id === focusProfile.id && follow.accepted)
      .flatMap((follow) => profiles.filter((profile) => profile.id === follow.follower_id));
    const following = state.follows
      .filter((follow) => follow.follower_id === focusProfile.id && follow.accepted)
      .flatMap((follow) => profiles.filter((profile) => profile.id === follow.following_id));
    return {
      visibility,
      followers:
        visibility === 'nobody'
          ? []
          : followers.slice(0, visibility === 'preview' ? 10 : undefined),
      following: visibility === 'everyone' ? following : [],
    };
  })();
  const terms = query.trim().toLocaleLowerCase('it');
  const showingSaved = view === 'profile' && focusProfile?.id === me.id && profileTab === 'saved';
  const hiddenSections = new Set(
    (state.explorePreferences ?? [])
      .filter((item) => item.user_id === me.id && item.hidden)
      .map((item) => item.section),
  );
  const followingIds = new Set(
    state.follows
      .filter((follow) => follow.follower_id === me.id && follow.accepted)
      .map((follow) => follow.following_id),
  );
  const myMutuals = new Set(
    state.follows
      .filter(
        (follow) =>
          follow.follower_id === me.id &&
          follow.accepted &&
          state.follows.some(
            (back) =>
              back.follower_id === follow.following_id &&
              back.following_id === me.id &&
              back.accepted,
          ),
      )
      .map((follow) => follow.following_id),
  );
  const contactSuggestions = profiles
    .filter((profile) => profile.id !== me.id && !followingIds.has(profile.id))
    .flatMap((profile) => {
      const via = state.follows.find(
        (follow) =>
          follow.accepted &&
          follow.following_id === profile.id &&
          myMutuals.has(follow.follower_id),
      );
      return via ? [{ profile, via: profiles.find((m) => m.id === via.follower_id) }] : [];
    })
    .slice(0, 5);
  const tagCounts = new Map<string, number>();
  for (const post of state.posts)
    for (const tag of hashtags(post.body)) tagCounts.set(tag, (tagCounts.get(tag) ?? 0) + 1);
  const trendingTags = [...tagCounts.entries()]
    .sort((a, b) => b[1] - a[1])
    .slice(0, 6)
    .map(([tag]) => tag);
  const savedIds = new Set(
    state.bookmarks.filter((b) => b.user_id === me.id).map((b) => b.post_id),
  );
  const savedPosts = demo
    ? state.bookmarks
        .filter((b) => b.user_id === me.id)
        .flatMap((b) =>
          visiblePosts.filter((p) => {
            const author = profiles.find((a) => a.id === p.author_id);
            return (
              p.id === b.post_id &&
              author &&
              (!author.is_private || author.id === me.id || followed.has(author.id)) &&
              !state.blocks.some(
                (block) => block.blocker_id === author.id && block.blocked_id === me.id,
              )
            );
          }),
        )
    : state.saved.posts.filter((p) => isActive(p, clock) && savedIds.has(p.id));
  const localFeedSource = view === 'post' ? visiblePosts : regularPosts;
  const feed = showingSaved
    ? savedPosts.filter((p) => p.kind !== 'story')
    : localFeedSource.filter(
        (p) =>
          p.kind !== 'story' &&
          (view === 'post'
            ? p.id === focusedPostId
            : view === 'reels'
              ? p.kind === 'reel'
              : view === 'profile'
                ? p.author_id === focusProfile?.id
                : view === 'search'
                  ? p.body.toLocaleLowerCase('it').includes(terms)
                  : p.author_id === me.id || followed.has(p.author_id)),
      );
  const remoteFeed =
    view === 'home' || view === 'search'
      ? (state.remotePosts ?? []).filter(
          (post) => view !== 'search' || post.body.toLocaleLowerCase('it').includes(terms),
        )
      : [];
  const combinedFeed = [
    ...feed.map((post) => ({ kind: 'local' as const, post })),
    ...remoteFeed.map((post) => ({ kind: 'remote' as const, post })),
  ].sort((a, b) => {
    if (a.kind !== b.kind) return a.kind === 'local' ? -1 : 1;
    return b.post.created_at.localeCompare(a.post.created_at);
  });
  const tags = [
    ...new Set(visiblePosts.filter((p) => !p.content_warning).flatMap((p) => hashtags(p.body))),
  ].slice(0, 4);
  const potentialFriends = profiles
    .filter((p) => p.id !== me.id && !followed.has(p.id))
    .slice(0, 3);
  const title =
    view === 'post'
      ? 'Post'
      : view === 'profile'
        ? (focusProfile?.display_name ?? 'Profilo')
        : view === 'settings'
          ? 'Le tue impostazioni'
          : view === 'moderation'
            ? 'Moderazione'
            : view === 'circles'
              ? 'Canali'
              : view === 'events'
                ? 'Eventi'
                : view === 'collaborations'
                  ? 'Collaborazioni'
                  : view === 'notifications'
                    ? 'Notifiche'
                    : (navigation.find((n) => n.id === view)?.label ?? 'Home');
  const currentConversation = profiles.find((p) => p.id === conversation);
  const conversationPeople =
    view === 'messages'
      ? profiles
          .filter(
            (person) =>
              person.id !== me.id &&
              (state.messages.some(
                (message) => message.sender_id === person.id || message.recipient_id === person.id,
              ) ||
                followed.has(person.id)),
          )
          .map((person) => {
            const directMessages = state.messages
              .filter(
                (message) =>
                  (message.sender_id === person.id && message.recipient_id === me.id) ||
                  (message.sender_id === me.id && message.recipient_id === person.id),
              )
              .toSorted((a, b) => b.created_at.localeCompare(a.created_at));
            const directShares = (state.shares ?? [])
              .filter(
                (share) =>
                  share.destination_type === 'chat' &&
                  ((share.user_id === me.id && share.destination_id === person.id) ||
                    (share.user_id === person.id && share.destination_id === me.id)),
              )
              .toSorted((a, b) => b.created_at.localeCompare(a.created_at));
            const latestMessage = directMessages[0];
            const latestShare = directShares[0];
            const latestAt =
              latestShare && (!latestMessage || latestShare.created_at > latestMessage.created_at)
                ? latestShare.created_at
                : latestMessage?.created_at;
            const preview =
              latestShare && latestShare.created_at === latestAt
                ? latestShare.note || 'Post condiviso'
                : latestMessage?.body || 'Inizia una conversazione';
            const unread = directMessages.filter(
              (message) =>
                message.recipient_id === me.id &&
                !(state.messageStates ?? []).find((item) => item.id === message.id)?.read_at,
            ).length;
            return { person, latestAt, preview, unread };
          })
          .toSorted((a, b) => (b.latestAt ?? '').localeCompare(a.latestAt ?? ''))
      : [];
  return (
    <div className={`app-shell ${demo ? 'is-demo' : ''}`}>
      <a className="skip-link" href="#main-content">
        Vai ai contenuti
      </a>
      {demo && (
        <div className="demo-banner">
          <span>
            <strong>Demo</strong> · Profili inventati, modifiche solo in questo browser.
          </span>
          <Link href="/">
            Torna all’ingresso <ArrowUpRight size={13} />
          </Link>
        </div>
      )}
      <aside className="sidebar">
        <Link href={demo ? '/demo' : '/'} className="wordmark" aria-label="SN, home">
          sn<span>●</span>
        </Link>
        <nav aria-label="Navigazione principale">
          {navigation.map((item) => (
            <button
              key={item.id}
              className={view === item.id ? 'active' : ''}
              aria-current={view === item.id ? 'page' : undefined}
              onClick={() => navigate(item.id)}
            >
              <item.icon size={23} strokeWidth={1.8} />
              <span>{item.label}</span>
            </button>
          ))}
        </nav>
        <button className="primary new-post" onClick={() => setComposer('post')}>
          <Plus size={21} /> Crea un post
        </button>
        <div className="sidebar-bottom">
          {state.isAdmin && (
            <button className="utility-link" onClick={() => navigate('moderation')}>
              <ShieldCheck size={19} />
              Moderazione
            </button>
          )}
          <button className="my-account" onClick={() => navigate('profile')}>
            <Avatar person={me} />
            <span>
              <strong data-user-copy>{me.display_name}</strong>
              <small>@{me.username}</small>
            </span>
            <ChevronRight size={18} />
          </button>
        </div>
      </aside>
      <div className="main-shell">
        <header className="topbar">
          <div className="mobile-wordmark" aria-hidden="true">
            sn<span>●</span>
          </div>
          <button
            className="top-search"
            type="button"
            aria-label="Cerca persone, post o hashtag"
            onClick={() => {
              setQuery('');
              navigate('search');
            }}
          >
            <Search size={17} />
          </button>
          <span className="beta-pill">Beta privata</span>
          <button
            className="top-action icon-button top-notifications"
            aria-label={unread ? `Notifiche, ${unread} da leggere` : 'Notifiche'}
            onClick={() => navigate('notifications')}
          >
            <Bell size={21} />
            {unread > 0 && <span className="top-notification-badge">{unread}</span>}
          </button>
          <button
            className="mobile-settings icon-button"
            aria-label="Il tuo profilo"
            onClick={() => navigate('profile')}
          >
            <UserRound size={21} />
          </button>
          {state.isAdmin && (
            <button
              className="mobile-settings icon-button"
              aria-label="Moderazione"
              onClick={() => navigate('moderation')}
            >
              <ShieldCheck size={21} />
            </button>
          )}
          {view === 'profile' && focusProfile?.id === me.id && (
            <button
              className="top-action icon-button"
              aria-label="Impostazioni"
              onClick={() => navigate('settings')}
            >
              <Settings size={21} />
            </button>
          )}
        </header>
        <div className="content-grid">
          <main id="main-content" className="feed-column">
            <header className="page-heading">
              <div>
                <h1>
                  {title}
                  <span className="heading-dot">.</span>
                </h1>
              </div>
              <button
                className="icon-button refresh"
                aria-label="Aggiorna"
                disabled={busy}
                onClick={refresh}
              >
                <RefreshCw size={18} />
              </button>
            </header>
            {view === 'home' && (
              <>
                <section className="stories" aria-label="Storie">
                  <button className="story-button" onClick={() => setComposer('story')}>
                    <span className="story-add">
                      <Plus size={25} />
                    </span>
                    <span>La tua storia</span>
                  </button>
                  {storyProfiles.map(({ profile: p, viewed }) => (
                    <button
                      className="story-button"
                      key={p.id}
                      onClick={() => setStory(firstStoryFor(p.id))}
                    >
                      <span className={`story-ring${viewed ? ' viewed' : ''}`}>
                        <Avatar person={p} size="large" />
                      </span>
                      <span data-user-copy>{p.display_name.split(' ')[0]}</span>
                    </button>
                  ))}
                </section>
                <div className="home-section-break" aria-hidden="true" />
              </>
            )}
            {view === 'search' && (
              <>
                <form className="search-box" onSubmit={(e) => e.preventDefault()}>
                  <Search size={20} />
                  <input
                    autoFocus
                    aria-label="Cerca persone o hashtag"
                    placeholder="Cerca persone, parole o #hashtag"
                    value={query}
                    onChange={(e) => setQuery(e.target.value)}
                  />
                  {query && (
                    <button
                      className="icon-button"
                      aria-label="Cancella ricerca"
                      onClick={() => setQuery('')}
                    >
                      <X size={18} />
                    </button>
                  )}
                </form>
                {!hiddenSections.has('contacts') && contactSuggestions.length > 0 && (
                  <section className="panel explore-section" aria-labelledby="explore-contacts">
                    <div className="explore-head">
                      <h2 id="explore-contacts">Chi seguono i tuoi contatti</h2>
                      <button
                        className="text-button"
                        onClick={() =>
                          act({ type: 'explore-preference', section: 'contacts', hidden: true })
                        }
                      >
                        Nascondi
                      </button>
                    </div>
                    <p className="muted fine">
                      Persone seguite da chi seguite a vicenda. Nessun punteggio o ranking.
                    </p>
                    <div className="people-results">
                      {contactSuggestions.map(({ profile, via }) => (
                        <div className="person-row" key={profile.id}>
                          <button
                            className="person-button"
                            onClick={() => navigate('profile', profile.id)}
                          >
                            <Avatar person={profile} />
                            <span>
                              <strong data-user-copy>{profile.display_name}</strong>
                              <small>
                                @{profile.username} · seguito da{' '}
                                <span data-user-copy>{via?.display_name ?? 'un contatto'}</span>
                              </small>
                            </span>
                          </button>
                          <button
                            className="follow-button"
                            disabled={busy}
                            onClick={() => act({ type: 'follow', user_id: profile.id })}
                          >
                            Segui
                          </button>
                        </div>
                      ))}
                    </div>
                  </section>
                )}
                {!hiddenSections.has('hashtags') && trendingTags.length > 0 && (
                  <section className="panel explore-section" aria-labelledby="explore-hashtags">
                    <div className="explore-head">
                      <h2 id="explore-hashtags">Argomenti scelti</h2>
                      <button
                        className="text-button"
                        onClick={() =>
                          act({ type: 'explore-preference', section: 'hashtags', hidden: true })
                        }
                      >
                        Nascondi
                      </button>
                    </div>
                    <p className="muted fine">Hashtag presenti nella Home, in ordine di uso.</p>
                    <div className="button-row">
                      {trendingTags.map((tag) => (
                        <button key={tag} className="secondary" onClick={() => search(`#${tag}`)}>
                          #{tag}
                        </button>
                      ))}
                    </div>
                  </section>
                )}
                {!hiddenSections.has('people') && (
                  <>
                    <h2 className="section-title">Persone</h2>
                    <div className="people-results">
                      {profiles
                        .filter((p) =>
                          `${p.display_name} ${p.username}`
                            .toLowerCase()
                            .includes(terms.replace(/^@/, '')),
                        )
                        .map((p) => (
                          <div className="person-row" key={p.id}>
                            <button
                              className="person-button"
                              onClick={() => navigate('profile', p.id)}
                            >
                              <Avatar person={p} />
                              <span>
                                <strong data-user-copy>{p.display_name}</strong>
                                <small>@{p.username}</small>
                              </span>
                            </button>
                            {p.id !== me.id && (
                              <button
                                className="follow-button"
                                disabled={busy}
                                onClick={() => act({ type: 'follow', user_id: p.id })}
                              >
                                {followLabel(p.id)}
                              </button>
                            )}
                          </div>
                        ))}
                    </div>
                  </>
                )}
                <h2 className="section-title">Conversazioni {query && <span>· {query}</span>}</h2>
              </>
            )}
            {view === 'circles' && (
              <CirclePanel
                state={state}
                demo={demo}
                busy={busy}
                now={clock}
                onAction={act}
                onProfile={(id) => navigate('profile', id)}
                onTag={search}
              />
            )}
            {view === 'events' && (
              <EventsPanel state={state} demo={demo} busy={busy} now={clock} onAction={act} />
            )}
            {view === 'collaborations' && (
              <CollaborationPanel state={state} demo={demo} busy={busy} onAction={act} />
            )}
            {view === 'profile' && focusProfile && (
              <section className="profile-card">
                <div className={`profile-cover ${focusProfile.color}`} aria-hidden="true" />
                <div className="profile-details">
                  <Avatar person={focusProfile} size="large" />
                  <h2 data-user-copy>{focusProfile.display_name}</h2>
                  <span className="muted">
                    @{focusProfile.username} ·{' '}
                    {focusProfile.is_private ? 'Profilo privato' : 'Profilo pubblico'}{' '}
                    {focusProfile.is_private && <LockKeyhole size={13} />}
                  </span>
                  {focusProfile.bio ? (
                    <p data-user-copy>{focusProfile.bio}</p>
                  ) : (
                    <p className="profile-bio-placeholder">Nessuna bio qui</p>
                  )}
                  {focusProfile.id === me.id ? (
                    <button className="secondary" onClick={() => navigate('settings')}>
                      Modifica profilo
                    </button>
                  ) : (
                    <div className="button-row">
                      <button
                        className="primary"
                        disabled={busy}
                        onClick={() => act({ type: 'follow', user_id: focusProfile.id })}
                      >
                        {followLabel(focusProfile.id)}
                      </button>
                      <button
                        className="secondary"
                        onClick={() => {
                          setConversation(focusProfile.id);
                          navigate('messages');
                        }}
                      >
                        Messaggio
                      </button>
                      <button
                        className="icon-button"
                        aria-label="Blocca utente"
                        onClick={() => act({ type: 'block', user_id: focusProfile.id })}
                      >
                        <Ban size={19} />
                      </button>
                    </div>
                  )}
                </div>
                {visibleProfileConnections && (
                  <div className="profile-connections">
                    {visibleProfileConnections.visibility === 'nobody' &&
                    focusProfile.id !== me.id ? (
                      <p className="muted fine">
                        Questa persona non mostra follower e profili seguiti.
                      </p>
                    ) : (
                      <>
                        <details>
                          <summary>{visibleProfileConnections.followers.length} follower</summary>
                          <div className="connection-list">
                            {visibleProfileConnections.followers.map((profile) => (
                              <button
                                key={profile.id}
                                onClick={() => navigate('profile', profile.id)}
                              >
                                <Avatar person={profile} size="small" />
                                <span>
                                  <strong data-user-copy>{profile.display_name}</strong>
                                  <small>@{profile.username}</small>
                                </span>
                              </button>
                            ))}
                          </div>
                        </details>
                        {visibleProfileConnections.visibility === 'everyone' && (
                          <details>
                            <summary>{visibleProfileConnections.following.length} seguiti</summary>
                            <div className="connection-list">
                              {visibleProfileConnections.following.map((profile) => (
                                <button
                                  key={profile.id}
                                  onClick={() => navigate('profile', profile.id)}
                                >
                                  <Avatar person={profile} size="small" />
                                  <span>
                                    <strong data-user-copy>{profile.display_name}</strong>
                                    <small>@{profile.username}</small>
                                  </span>
                                </button>
                              ))}
                            </div>
                          </details>
                        )}
                        {visibleProfileConnections.visibility === 'preview' &&
                          focusProfile.id !== me.id && (
                            <p className="muted fine">
                              Sono visibili gli ultimi 10 follower. I profili seguiti restano
                              privati.
                            </p>
                          )}
                      </>
                    )}
                  </div>
                )}
              </section>
            )}
            {view === 'profile' && focusProfile?.id === me.id && (
              <>
                <div className="profile-tabs" aria-label="Contenuti del tuo profilo">
                  <button
                    aria-pressed={profileTab === 'posts'}
                    onClick={() => setProfileTab('posts')}
                  >
                    I tuoi post
                  </button>
                  <button
                    aria-pressed={profileTab === 'saved'}
                    onClick={() => setProfileTab('saved')}
                  >
                    <Bookmark size={17} /> Salvati
                  </button>
                </div>
                {showingSaved && (
                  <p className="saved-help">
                    Solo tu puoi vedere questa raccolta. Un post non sarà più visibile qui se viene
                    eliminato o se perdi l’accesso.
                  </p>
                )}
              </>
            )}
            {['home', 'search', 'profile', 'reels', 'post'].includes(view) && (
              <>
                {view === 'post' && (
                  <button className="text-button post-back" onClick={() => navigate('messages')}>
                    Torna ai messaggi
                  </button>
                )}
                {combinedFeed.map((item, index) =>
                  item.kind === 'local' ? (
                    <PostCard
                      key={item.post.id}
                      post={item.post}
                      state={state}
                      demo={demo}
                      priority={index === 0}
                      now={clock}
                      onAction={act}
                      onProfile={(id) => navigate('profile', id)}
                      onTag={search}
                    />
                  ) : (
                    <RemotePostCard
                      key={item.post.id}
                      post={item.post}
                      busy={busy}
                      onAction={act}
                    />
                  ),
                )}
                {!combinedFeed.length && (
                  <Empty
                    kind={
                      showingSaved
                        ? 'saved'
                        : view === 'reels'
                          ? 'media'
                          : view === 'search'
                            ? 'search'
                            : 'feed'
                    }
                    title={
                      showingSaved
                        ? 'Nessun post salvato.'
                        : view === 'reels'
                          ? 'Nessun reel.'
                          : view === 'search'
                            ? 'Nessun post trovato.'
                            : 'Nessun post da mostrare.'
                    }
                  >
                    {showingSaved ? (
                      <>Usa «Salva» sotto un post per ritrovarlo qui. La raccolta è privata.</>
                    ) : view === 'reels' ? (
                      <>
                        Condividi un video breve, fino a 20 secondi.
                        <button className="secondary" onClick={() => setComposer('reel')}>
                          Crea un reel <Plus size={16} />
                        </button>
                      </>
                    ) : view === 'search' ? (
                      'Prova un’altra parola o cerca il nome di un amico.'
                    ) : (
                      'I nuovi post compariranno qui. Segui un amico o scrivi qualcosa.'
                    )}
                  </Empty>
                )}
                {showingSaved && !demo && state.saved.nextCursor && (
                  <button
                    className="secondary full"
                    disabled={busy}
                    onClick={async () => {
                      const cursor = state.saved.nextCursor!;
                      setBusy(true);
                      try {
                        const page = await request(
                          `saved?before=${encodeURIComponent(cursor.created_at)}&post_id=${cursor.post_id}`,
                        );
                        setState((s) =>
                          s
                            ? {
                                ...s,
                                saved: {
                                  posts: [
                                    ...new Map(
                                      [...s.saved.posts, ...page.posts].map((p) => [p.id, p]),
                                    ).values(),
                                  ],
                                  nextCursor: page.nextCursor,
                                },
                              }
                            : s,
                        );
                      } catch (error) {
                        setNotice(
                          error instanceof Error
                            ? error.message
                            : 'Post salvati non caricati. Controlla la connessione e riprova.',
                        );
                      } finally {
                        setBusy(false);
                      }
                    }}
                  >
                    {busy ? 'Caricamento…' : 'Carica altri salvati'}
                  </button>
                )}
                {!showingSaved && state.nextCursor && (
                  <button
                    className="secondary full"
                    disabled={busy}
                    onClick={async () => {
                      const cursor = state.nextCursor!;
                      const userId = state.me.id;
                      setBusy(true);
                      try {
                        const result = await request(`posts?before=${encodeURIComponent(cursor)}`);
                        setState((current) =>
                          current && current.me.id === userId && current.nextCursor === cursor
                            ? {
                                ...current,
                                posts: [
                                  ...new Map(
                                    [...current.posts, ...result.posts].map((post) => [
                                      post.id,
                                      post,
                                    ]),
                                  ).values(),
                                ],
                                nextCursor: result.nextCursor,
                              }
                            : current,
                        );
                      } catch (e) {
                        setNotice(
                          e instanceof Error
                            ? e.message
                            : 'Post precedenti non caricati. Controlla la connessione e riprova.',
                        );
                      } finally {
                        setBusy(false);
                      }
                    }}
                  >
                    {busy ? 'Caricamento…' : 'Carica post precedenti'}
                  </button>
                )}
                {combinedFeed.length > 0 && !state.nextCursor && (
                  <div className="feed-end" role="note" aria-label="Fine dei post disponibili">
                    <Check size={18} />
                  </div>
                )}
              </>
            )}
            {view === 'messages' && (
              <section className="messages-panel">
                <div className="message-mode" role="tablist" aria-label="Tipo di conversazione">
                  <button
                    role="tab"
                    aria-selected={messageMode === 'people'}
                    onClick={() => setMessageMode('people')}
                  >
                    Persone
                  </button>
                  <button
                    role="tab"
                    aria-selected={messageMode === 'groups'}
                    onClick={() => setMessageMode('groups')}
                  >
                    Gruppi
                  </button>
                  <button
                    role="tab"
                    aria-selected={messageMode === 'activities'}
                    onClick={() => setMessageMode('activities')}
                  >
                    <UsersRound size={16} /> Attività
                  </button>
                </div>
                {messageMode === 'activities' ? (
                  <div className="message-activities">
                    <div className="activity-navigation" aria-label="Attività condivise">
                      <button
                        className={activityMode === 'channels' ? 'selected' : ''}
                        aria-pressed={activityMode === 'channels'}
                        onClick={() => setActivityMode('channels')}
                      >
                        <CircleUserRound size={18} /> Canali
                      </button>
                      <button
                        className={activityMode === 'events' ? 'selected' : ''}
                        aria-pressed={activityMode === 'events'}
                        onClick={() => setActivityMode('events')}
                      >
                        <CalendarDays size={18} /> Eventi
                      </button>
                      <button
                        className={activityMode === 'collaborations' ? 'selected' : ''}
                        aria-pressed={activityMode === 'collaborations'}
                        onClick={() => setActivityMode('collaborations')}
                      >
                        <Handshake size={18} /> Collaborazioni
                      </button>
                    </div>
                    {activityMode === 'channels' && (
                      <CirclePanel
                        state={state}
                        demo={demo}
                        busy={busy}
                        now={clock}
                        onAction={act}
                        onProfile={(id) => navigate('profile', id)}
                        onTag={search}
                      />
                    )}
                    {activityMode === 'events' && (
                      <EventsPanel
                        state={state}
                        demo={demo}
                        busy={busy}
                        now={clock}
                        onAction={act}
                      />
                    )}
                    {activityMode === 'collaborations' && (
                      <CollaborationPanel state={state} demo={demo} busy={busy} onAction={act} />
                    )}
                  </div>
                ) : messageMode === 'groups' ? (
                  <GroupChatPanel
                    demo={demo}
                    me={me}
                    profiles={profiles}
                    eligible={profiles.filter(
                      (person) =>
                        person.id !== me.id &&
                        state.follows.some(
                          (follow) =>
                            follow.follower_id === me.id &&
                            follow.following_id === person.id &&
                            follow.accepted,
                        ) &&
                        state.follows.some(
                          (follow) =>
                            follow.follower_id === person.id &&
                            follow.following_id === me.id &&
                            follow.accepted,
                        ),
                    )}
                    onNotice={setNotice}
                  />
                ) : (
                  <>
                    <div className="conversation-list" aria-label="Conversazioni">
                      {conversationPeople.map(({ person, latestAt, preview, unread }) => (
                        <button
                          key={person.id}
                          className={conversation === person.id ? 'selected' : ''}
                          aria-label={person.display_name.split(' ')[0]}
                          onClick={async () => {
                            setConversation(person.id);
                            if (!demo) {
                              try {
                                const messages = await request(`messages?user=${person.id}`);
                                setState((s) =>
                                  s
                                    ? {
                                        ...s,
                                        messages: [
                                          ...s.messages.filter(
                                            (m) =>
                                              !messages.some((n: { id: string }) => n.id === m.id),
                                          ),
                                          ...messages,
                                        ],
                                      }
                                    : s,
                                );
                              } catch (e) {
                                setNotice(
                                  e instanceof Error
                                    ? e.message
                                    : 'Messaggi non caricati. Riapri la conversazione e riprova.',
                                );
                              }
                            }
                          }}
                        >
                          <Avatar person={person} />
                          <span className="conversation-copy">
                            <strong data-user-copy>{person.display_name}</strong>
                            <small className={unread ? 'unread' : ''} data-user-copy>
                              {preview}
                              {latestAt && (
                                <time dateTime={latestAt}>
                                  {' '}
                                  · {relativeTime(latestAt, language)}
                                </time>
                              )}
                            </small>
                          </span>
                          {unread > 0 && (
                            <span
                              className="conversation-unread"
                              aria-label={`${unread} da leggere`}
                            >
                              {unread}
                            </span>
                          )}
                        </button>
                      ))}
                    </div>
                    {currentConversation ? (
                      <ChatConversation
                        key={currentConversation.id}
                        me={me}
                        person={currentConversation}
                        demo={demo}
                        messages={state.messages.filter(
                          (m) =>
                            (m.sender_id === conversation && m.recipient_id === me.id) ||
                            (m.recipient_id === conversation && m.sender_id === me.id),
                        )}
                        allowed={
                          state.follows.some(
                            (f) =>
                              f.follower_id === me.id &&
                              f.following_id === conversation &&
                              f.accepted,
                          ) &&
                          state.follows.some(
                            (f) =>
                              f.follower_id === conversation &&
                              f.following_id === me.id &&
                              f.accepted,
                          )
                        }
                        onSend={act}
                        onOpenPost={openSharedPost}
                      />
                    ) : (
                      <Empty title="Scegli una persona." kind="messages">
                        Le conversazioni iniziano con due parole.
                      </Empty>
                    )}
                  </>
                )}
              </section>
            )}
            {view === 'notifications' && (
              <section className="panel">
                <div className="section-top">
                  <h2>Le ultime novità</h2>
                  <button
                    className="text-button"
                    disabled={busy || !unread}
                    onClick={() => act({ type: 'read-notifications' })}
                  >
                    Segna come lette <Check size={15} />
                  </button>
                </div>
                {state.notifications.length === 0 && (
                  <Empty title="Nessuna notifica." kind="notifications">
                    Richieste di follow, risposte e mi piace compariranno qui.
                  </Empty>
                )}
                {state.notifications.map((n) => {
                  const actor = profiles.find((p) => p.id === n.actor_id);
                  const pending = state.follows.some(
                    (f) => f.follower_id === n.actor_id && f.following_id === me.id && !f.accepted,
                  );
                  return (
                    <div className={`notification ${n.read ? '' : 'unread'}`} key={n.id}>
                      <Avatar person={actor} />
                      <div>
                        <p>
                          <button
                            className="inline-name"
                            onClick={() => navigate('profile', n.actor_id)}
                          >
                            <span data-user-copy>{actor?.display_name ?? 'Utente'}</span>
                          </button>{' '}
                          {n.kind === 'note_approved'
                            ? 'ha approvato la tua nota della comunità.'
                            : n.kind === 'note_rejected'
                              ? 'non ha approvato la tua nota. Il motivo è disponibile sotto il post.'
                              : n.kind === 'likes'
                                ? 'ha messo mi piace al tuo post.'
                                : n.kind === 'comments'
                                  ? 'ha risposto al tuo post.'
                                  : n.kind === 'message'
                                    ? 'ti ha scritto.'
                                    : n.kind === 'group_message'
                                      ? 'ha scritto in un gruppo.'
                                      : n.kind === 'event_update'
                                        ? 'ha pubblicato un aggiornamento per un evento.'
                                        : n.kind === 'event_cancelled'
                                          ? 'ha annullato un evento.'
                                          : n.kind === 'mention'
                                            ? 'ti ha menzionato in un post.'
                                            : n.kind === 'request'
                                              ? 'ha chiesto di seguirti.'
                                              : 'ha iniziato a seguirti.'}
                        </p>
                        <small>{relativeTime(n.created_at, language)}</small>
                        {n.kind === 'group_message' && (
                          <button
                            className="text-button notification-group-link"
                            onClick={() => {
                              setMessageMode('groups');
                              navigate('messages');
                            }}
                          >
                            Apri i gruppi
                          </button>
                        )}
                        {(n.kind === 'event_update' || n.kind === 'event_cancelled') && (
                          <button
                            className="text-button"
                            onClick={() => {
                              setMessageMode('activities');
                              setActivityMode('events');
                              navigate('messages');
                            }}
                          >
                            Apri gli eventi
                          </button>
                        )}
                        {pending && (
                          <div className="button-row">
                            <button
                              className="secondary"
                              disabled={busy}
                              onClick={() =>
                                act({ type: 'accept', user_id: n.actor_id, accept: true })
                              }
                            >
                              Accetta
                            </button>
                            <button
                              className="text-button"
                              disabled={busy}
                              onClick={() =>
                                act({ type: 'accept', user_id: n.actor_id, accept: false })
                              }
                            >
                              Rifiuta
                            </button>
                          </div>
                        )}
                      </div>
                    </div>
                  );
                })}
              </section>
            )}
            {view === 'settings' && (
              <>
                {state.isAdmin && (
                  <section className="panel">
                    <h2>Moderazione</h2>
                    <p className="muted">
                      Leggi le segnalazioni e verifica le note proposte dalla comunità.
                    </p>
                    <button className="secondary" onClick={() => navigate('moderation')}>
                      Apri moderazione
                    </button>
                  </section>
                )}
                <section className="panel">
                  <h2>Come ti presenti</h2>
                  <form
                    key={me.id}
                    onSubmit={async (e) => {
                      e.preventDefault();
                      const f = new FormData(e.currentTarget);
                      await act({
                        type: 'profile',
                        display_name: String(f.get('display_name')),
                        bio: String(f.get('bio')),
                        is_private: f.get('is_private') === 'on',
                        connections_visibility: String(f.get('connections_visibility')) as
                          'everyone' | 'nobody' | 'preview',
                      });
                    }}
                  >
                    <label>
                      Nome visualizzato
                      <input
                        name="display_name"
                        defaultValue={me.display_name}
                        required
                        maxLength={60}
                      />
                    </label>
                    <label>
                      Due righe su di te
                      <textarea name="bio" defaultValue={me.bio} maxLength={300} rows={3} />
                    </label>
                    <label className="toggle-label">
                      <span>
                        <strong>Account privato</strong>
                        <small>
                          Solo i follower che approvi vedono i tuoi post. Nome e bio restano
                          visibili nella community.
                        </small>
                      </span>
                      <input name="is_private" type="checkbox" defaultChecked={me.is_private} />
                    </label>
                    <label>
                      Visibilità di follower e seguiti
                      <select
                        name="connections_visibility"
                        defaultValue={me.connections_visibility ?? 'everyone'}
                      >
                        <option value="everyone">Mostra follower e seguiti a tutti</option>
                        <option value="nobody">Non mostrarli a nessuno</option>
                        <option value="preview">
                          Mostra a tutti gli ultimi 10 follower; nascondi i seguiti
                        </option>
                      </select>
                      <small>
                        Questa scelta è indipendente dal fatto che il profilo sia pubblico o
                        privato.
                      </small>
                    </label>
                    <button className="primary" disabled={busy}>
                      Salva modifiche <Check size={17} />
                    </button>
                  </form>
                </section>
                <section className="panel">
                  <h2>Federazione</h2>
                  <p className="muted">
                    Consenti ai social compatibili, come Mastodon e Pixelfed, di trovare il tuo
                    profilo e leggere i post pubblici. L’anteprima locale verifica le richieste di
                    follow e prepara l’accettazione, ma non la consegna agli altri server.
                  </p>
                  {me.is_private && (
                    <p className="fine">Rendi pubblico il profilo per attivare questa scelta.</p>
                  )}
                  <button
                    className={me.federation_enabled ? 'secondary' : 'primary'}
                    disabled={busy || me.is_private}
                    onClick={() => act({ type: 'federation', enabled: !me.federation_enabled })}
                  >
                    {me.federation_enabled ? 'Disattiva federazione' : 'Attiva federazione'}
                  </button>
                </section>
                <section className="panel">
                  <h2>Il tuo spazio</h2>
                  <p>{(state.usage.bytes / 1024 / 1024).toFixed(1)} MB usati su 40 MB</p>
                  <progress max={LIMITS.user} value={state.usage.bytes} />
                  <p className="muted fine">
                    Per restare nel piano gratuito, la beta ospita fino a 20 persone. Gli upload si
                    fermano al limite; nessun acquisto automatico.
                  </p>
                </section>
                <SecuritySettings demo={demo} />
                <ThemeSettings />
                <LanguageSettings />
                <DigestPanel state={state} busy={busy} onAction={act} />
                <section className="panel">
                  <h2>Menzioni</h2>
                  <p className="muted">
                    Chi ti menziona genera una sola notifica, che puoi silenziare. Nessuna notifica
                    arriva da persone bloccate o da contenuti che non puoi vedere.
                  </p>
                  <button
                    className={
                      (state.mentionPreferences?.[0]?.mentions_enabled ?? true)
                        ? 'secondary'
                        : 'primary'
                    }
                    disabled={busy}
                    onClick={() =>
                      act({
                        type: 'mention-preference',
                        enabled: !(state.mentionPreferences?.[0]?.mentions_enabled ?? true),
                      })
                    }
                  >
                    {(state.mentionPreferences?.[0]?.mentions_enabled ?? true)
                      ? 'Silenzia le menzioni'
                      : 'Riattiva le menzioni'}
                  </button>
                </section>
                <section className="panel">
                  <h2>Scoperta</h2>
                  <p className="muted">
                    Esplora mostra solo percorsi espliciti. Puoi nascondere ogni sezione e
                    riattivarla qui. Nessun feed «Per te» e nessuna classifica.
                  </p>
                  {(
                    [
                      ['contacts', 'Chi seguono i tuoi contatti'],
                      ['hashtags', 'Argomenti scelti'],
                      ['people', 'Ricerca persone'],
                    ] as const
                  ).map(([section, label]) => {
                    const hidden = hiddenSections.has(section);
                    return (
                      <div className="person-row" key={section}>
                        <span>{label}</span>
                        <button
                          className="text-button"
                          disabled={busy}
                          onClick={() =>
                            act({ type: 'explore-preference', section, hidden: !hidden })
                          }
                        >
                          {hidden ? 'Mostra' : 'Nascondi'}
                        </button>
                      </div>
                    );
                  })}
                </section>
                <section className="panel">
                  <h2>I tuoi dati, le tue scelte</h2>
                  <p className="muted">
                    L’esportazione JSON include profilo, post, commenti e messaggi. I file
                    multimediali si scaricano separatamente dai post. I messaggi cifrati restano
                    cifrati nel JSON; le chiavi private rimangono in questo browser.
                  </p>
                  <button
                    className="secondary"
                    onClick={async () => {
                      try {
                        download(
                          demo
                            ? state
                            : {
                                ...(await request('export')),
                                local_messages: await import('@/lib/client/chat-store').then(
                                  (module) => module.localMessages(me.id),
                                ),
                              },
                          'sn-dati.json',
                        );
                        setNotice('Esportazione pronta.');
                      } catch (e) {
                        setNotice(
                          e instanceof Error
                            ? e.message
                            : 'Dati non esportati. Controlla la connessione e riprova.',
                        );
                      }
                    }}
                  >
                    <Download size={18} />
                    Esporta i miei dati
                  </button>
                  <button className="text-button danger-text" onClick={() => setDeleteOpen(true)}>
                    <Trash2 size={17} />
                    {demo ? 'Cancella i dati della demo' : 'Elimina il mio account'}
                  </button>
                  <Link className="subtle-link" href="/privacy">
                    Leggi privacy e regole della beta <ArrowUpRight size={13} />
                  </Link>
                </section>
                {state.blocks.length > 0 && (
                  <section className="panel">
                    <h2>Account bloccati</h2>
                    {state.blocks.map((b) => (
                      <div className="person-row" key={b.blocked_id}>
                        <span>
                          {state.profiles.find((p) => p.id === b.blocked_id)?.display_name ??
                            'Account bloccato'}
                        </span>
                        <button
                          className="text-button"
                          onClick={() => act({ type: 'block', user_id: b.blocked_id })}
                        >
                          Sblocca
                        </button>
                      </div>
                    ))}
                  </section>
                )}
                <button
                  className="secondary"
                  onClick={async () => {
                    if (demo) router.push('/');
                    else
                      try {
                        await request('auth/logout', {});
                        setState(null);
                      } catch (e) {
                        setNotice(
                          e instanceof Error
                            ? e.message
                            : 'Uscita non completata. Controlla la connessione e riprova.',
                        );
                      }
                  }}
                >
                  <LogOut size={18} />
                  {demo ? 'Esci dalla demo' : 'Esci da SN'}
                </button>
              </>
            )}
            {view === 'moderation' && (
              <section className="panel">
                <NotesReview state={state} onAction={act} />
                <section aria-labelledby="moderation-accounts-title">
                  <h2 id="moderation-accounts-title">Gestione account</h2>
                  <p className="muted">
                    La sospensione blocca subito l’accesso ai dati. Gli account dei moderatori non
                    possono essere sospesi da qui.
                  </p>
                  <ul className="group-members">
                    {(state.moderationAccounts ?? []).map((account) => (
                      <li key={account.id}>
                        <span>
                          <strong data-user-copy>{account.display_name}</strong>
                          <small>
                            @{account.username}
                            {account.is_admin
                              ? ' · moderatore'
                              : account.disabled
                                ? account.ban_expires_at
                                  ? ' · ban temporaneo'
                                  : ' · ban permanente'
                                : ' · attivo'}
                          </small>
                          {account.disabled && account.ban_expires_at && (
                            <small>
                              <span>Scadenza del ban</span>:{' '}
                              <time dateTime={account.ban_expires_at}>
                                {new Date(account.ban_expires_at).toLocaleString(language)}
                              </time>
                            </small>
                          )}
                        </span>
                        {!account.is_admin && (
                          <button
                            className={account.disabled ? 'secondary' : 'danger'}
                            disabled={busy}
                            onClick={() =>
                              setAccountDecision({
                                id: account.id,
                                disabled: !account.disabled,
                              })
                            }
                          >
                            {account.disabled ? 'Ripristina' : 'Sospendi'}
                          </button>
                        )}
                      </li>
                    ))}
                  </ul>
                </section>
                <h2>Segnalazioni da leggere</h2>
                <p className="muted">
                  La beta usa moderazione manuale. Le decisioni automatiche potranno essere aggiunte
                  in seguito.
                </p>
                {state.reports
                  .filter((r) => r.status === 'open')
                  .map((r) => (
                    <div className="report" key={r.id}>
                      <strong>Segnalazione · {relativeTime(r.created_at, language)}</strong>
                      <p data-user-copy>{r.reason}</p>
                      <blockquote>
                        {state.posts.find((p) => p.id === r.post_id)?.body ??
                          'Post non presente nel feed caricato.'}
                      </blockquote>
                      <div className="button-row">
                        <button
                          className="danger"
                          disabled={busy}
                          onClick={() => act({ type: 'moderate', report_id: r.id, remove: true })}
                        >
                          Rimuovi post
                        </button>
                        <button
                          className="secondary"
                          disabled={busy}
                          onClick={() => act({ type: 'moderate', report_id: r.id, remove: false })}
                        >
                          Archivia
                        </button>
                      </div>
                    </div>
                  ))}
                {!state.reports.some((r) => r.status === 'open') && (
                  <Empty title="Nessuna segnalazione aperta." kind="moderation">
                    Le segnalazioni dei tuoi amici arriveranno qui.
                  </Empty>
                )}
                <section aria-labelledby="remote-reports-title">
                  <h2 id="remote-reports-title">Contenuti dal Fediverso</h2>
                  <p className="muted">
                    Nascondere un contenuto lo rimuove dai feed di SN. Non lo cancella dal server
                    d’origine.
                  </p>
                  {(state.remoteReports ?? [])
                    .filter((report) => report.status === 'open')
                    .map((report) => {
                      const remote = state.remotePosts?.find(
                        (post) => post.id === report.object_id,
                      );
                      let origin = report.remote_actor;
                      try {
                        origin = new URL(report.remote_actor).host;
                      } catch {}
                      return (
                        <div className="report" key={report.id}>
                          <strong>
                            Segnalazione federata · {relativeTime(report.created_at, language)}
                          </strong>
                          <p data-user-copy>{report.reason}</p>
                          <blockquote data-user-copy>
                            {remote?.body ?? 'Contenuto non presente nel feed caricato.'}
                          </blockquote>
                          <p className="fine muted">Origine: {origin}</p>
                          <div className="button-row">
                            <button
                              className="danger"
                              disabled={busy}
                              onClick={() =>
                                act({ type: 'moderate-remote', report_id: report.id, hide: true })
                              }
                            >
                              Nascondi da SN
                            </button>
                            <button
                              className="secondary"
                              disabled={busy}
                              onClick={() =>
                                act({ type: 'moderate-remote', report_id: report.id, hide: false })
                              }
                            >
                              Archivia
                            </button>
                          </div>
                        </div>
                      );
                    })}
                  {!(state.remoteReports ?? []).some((report) => report.status === 'open') && (
                    <p className="fine muted">Nessun contenuto federato da esaminare.</p>
                  )}
                </section>
                <section
                  className="instance-moderation"
                  aria-labelledby="instance-moderation-title"
                >
                  <h2 id="instance-moderation-title">Istanze federate</h2>
                  <p className="muted">
                    Il blocco interrompe recupero chiavi e nuove consegne verso quel server. I
                    contenuti già ricevuti restano soggetti alle decisioni prese sopra.
                  </p>
                  <form
                    className="moderation-instance-form"
                    onSubmit={async (event) => {
                      event.preventDefault();
                      const element = event.currentTarget;
                      const form = new FormData(element);
                      const ok = await act({
                        type: 'moderate-instance',
                        hostname: String(form.get('hostname')),
                        blocked: true,
                        reason: String(form.get('reason')),
                      });
                      if (ok) element.reset();
                    }}
                  >
                    <label>
                      Server da bloccare
                      <input
                        name="hostname"
                        placeholder="social.example"
                        maxLength={253}
                        required
                      />
                    </label>
                    <label>
                      Motivo della decisione
                      <textarea name="reason" minLength={10} maxLength={500} rows={3} required />
                    </label>
                    <button className="danger" disabled={busy}>
                      Blocca istanza
                    </button>
                  </form>
                  {(state.federationBlocks ?? []).length ? (
                    <ul className="group-members">
                      {(state.federationBlocks ?? []).map((block) => (
                        <li key={block.hostname}>
                          <span>
                            <strong>{block.hostname}</strong>
                            <small data-user-copy>{block.reason}</small>
                          </span>
                          <button
                            className="secondary"
                            disabled={busy}
                            onClick={() => setInstanceDecision(block.hostname)}
                          >
                            Sblocca
                          </button>
                        </li>
                      ))}
                    </ul>
                  ) : (
                    <p className="fine muted">Nessuna istanza bloccata.</p>
                  )}
                </section>
                <section className="moderation-history" aria-labelledby="moderation-history-title">
                  <h2 id="moderation-history-title">Registro delle decisioni</h2>
                  <p className="muted">
                    Conserva il moderatore, l’azione, il contenuto interessato e la data.
                  </p>
                  {(state.moderationAudit ?? []).length ? (
                    <ol className="audit-list">
                      {(state.moderationAudit ?? []).map((entry) => {
                        const moderator = state.profiles.find((p) => p.id === entry.moderator_id);
                        return (
                          <li key={entry.id}>
                            <span>
                              <strong>{auditLabels[entry.action]}</strong>
                              <small className="audit-target">
                                {auditTargetLabels[entry.target_type]} ·{' '}
                                {entry.target_type === 'instance'
                                  ? entry.target_id
                                  : entry.target_id.slice(0, 8)}
                              </small>
                              {entry.reason && <small data-user-copy>{entry.reason}</small>}
                              {entry.action === 'account_suspended' && (
                                <small>
                                  {entry.ban_expires_at ? (
                                    <>
                                      <span>Scadenza del ban</span>:{' '}
                                      <time dateTime={entry.ban_expires_at}>
                                        {new Date(entry.ban_expires_at).toLocaleString(language)}
                                      </time>
                                    </>
                                  ) : (
                                    <span>Ban permanente</span>
                                  )}
                                </small>
                              )}
                            </span>
                            <span>
                              <span data-user-copy>
                                {moderator?.display_name ?? 'Account rimosso'}
                              </span>{' '}
                              · {relativeTime(entry.created_at, language)}
                            </span>
                          </li>
                        );
                      })}
                    </ol>
                  ) : (
                    <p className="fine muted">Nessuna decisione registrata.</p>
                  )}
                </section>
              </section>
            )}
          </main>
          <aside className="right-rail">
            <section className="rail-section">
              <div className="section-top">
                <h2>Ci sono anche</h2>
                <Users size={17} />
              </div>
              {potentialFriends.map((p) => (
                <div className="person-row" key={p.id}>
                  <button className="person-button" onClick={() => navigate('profile', p.id)}>
                    <Avatar person={p} />
                    <span>
                      <strong data-user-copy>{p.display_name}</strong>
                      <small>@{p.username}</small>
                    </span>
                  </button>
                  <button
                    className="follow-button"
                    disabled={busy}
                    onClick={() => act({ type: 'follow', user_id: p.id })}
                  >
                    {followLabel(p.id)}
                  </button>
                </div>
              ))}
              {potentialFriends.length === 0 && (
                <p className="muted fine">Conosci già tutti, per ora.</p>
              )}
            </section>
            <section className="rail-section">
              <h2>Argomenti</h2>
              {tags.length ? (
                tags.map((tag) => (
                  <button className="topic-row" key={tag} onClick={() => search('#' + tag)}>
                    <span>
                      <strong>#{tag}</strong>
                      <small>
                        {visiblePosts.filter((p) => hashtags(p.body).includes(tag)).length} post
                        nella Home
                      </small>
                    </span>
                    <ArrowUpRight size={15} />
                  </button>
                ))
              ) : (
                <p className="muted fine">
                  Aggiungi un #hashtag a un post per iniziare un argomento.
                </p>
              )}
            </section>
          </aside>
        </div>
      </div>
      <nav className="mobile-nav" aria-label="Navigazione mobile">
        <button
          className={view === 'home' ? 'active' : ''}
          onClick={() => navigate('home')}
          aria-label="Home"
        >
          <Home size={22} />
        </button>
        <button
          className={view === 'search' ? 'active' : ''}
          onClick={() => navigate('search')}
          aria-label="Esplora"
        >
          <Search size={22} />
        </button>
        <button
          aria-label="Crea un post"
          className="mobile-create"
          onClick={() => setComposer('post')}
        >
          <Plus size={23} />
        </button>
        <button
          className={view === 'messages' ? 'active' : ''}
          onClick={() => navigate('messages')}
          aria-label="Messaggi"
        >
          <MessageCircle size={22} />
        </button>
        <button
          className={view === 'profile' ? 'active' : ''}
          onClick={() => navigate('profile')}
          aria-label="Il tuo profilo"
        >
          <UserRound size={22} />
        </button>
      </nav>
      {notice && (
        <div className="toast" role="status">
          {notice}
          <button onClick={() => setNotice('')} aria-label="Chiudi avviso">
            <X size={17} />
          </button>
        </div>
      )}
      {!demo && !me.onboarded_at && (
        <WelcomeOnboarding
          firstName={me.display_name.split(' ')[0]}
          onAction={act}
          onSettings={() => navigate('settings')}
        />
      )}
      {composer && (
        <Composer
          me={me}
          demo={demo}
          initialKind={composer}
          circles={(state.circles ?? []).filter(
            (circle) =>
              !circle.archived_at &&
              (state.circleMembers ?? []).some(
                (member) =>
                  member.circle_id === circle.id &&
                  member.user_id === me.id &&
                  member.status === 'active',
              ),
          )}
          onClose={() => setComposer(null)}
          onPost={act}
          getLastError={() => lastActionError.current}
        />
      )}
      {story && (
        <StoryPlayer
          stories={stories}
          startId={story.id}
          profiles={profiles}
          demo={demo}
          meId={me.id}
          storyViews={state.storyViews ?? []}
          onViewed={(storyId) => {
            if (!viewedStoryIds.has(storyId)) void act({ type: 'view-story', story_id: storyId });
          }}
          onClose={() => setStory(null)}
        />
      )}
      {accountDecision && (
        <Modal
          title={`${accountDecision.disabled ? 'Sospendere' : 'Ripristinare'} ${
            state.moderationAccounts?.find((account) => account.id === accountDecision.id)
              ?.display_name ?? 'questo account'
          }?`}
          onClose={() => setAccountDecision(null)}
        >
          <p>
            {accountDecision.disabled
              ? 'La persona perderà subito l’accesso a SN. I contenuti restano conservati.'
              : 'La persona potrà accedere di nuovo a SN e ai propri contenuti.'}
          </p>
          <form
            onSubmit={async (event) => {
              event.preventDefault();
              const form = new FormData(event.currentTarget);
              const ok = await act({
                type: 'moderate-account',
                user_id: accountDecision.id,
                disabled: accountDecision.disabled,
                reason: String(form.get('reason')),
                duration: accountDecision.disabled
                  ? banDuration.parse(form.get('duration'))
                  : 'permanent',
              });
              if (ok) setAccountDecision(null);
            }}
          >
            {accountDecision.disabled && (
              <>
                <label>
                  Durata del ban
                  <select
                    name="duration"
                    defaultValue="3_days"
                    required
                    disabled={busy}
                    aria-describedby="ban-duration-help"
                  >
                    <option value="3_days">3 giorni</option>
                    <option value="1_month">1 mese</option>
                    <option value="6_months">6 mesi</option>
                    <option value="1_year">1 anno</option>
                    <option value="permanent">Permanente</option>
                  </select>
                </label>
                <p id="ban-duration-help" className="fine muted">
                  I ban temporanei scadono automaticamente. Il ban permanente resta attivo finché un
                  moderatore non lo revoca.
                </p>
              </>
            )}
            <label>
              Motivo della decisione
              <textarea name="reason" minLength={10} maxLength={500} rows={4} required autoFocus />
            </label>
            <div className="button-row">
              <button type="button" className="secondary" onClick={() => setAccountDecision(null)}>
                Annulla
              </button>
              <button className={accountDecision.disabled ? 'danger' : 'primary'} disabled={busy}>
                {busy
                  ? 'Salvataggio…'
                  : accountDecision.disabled
                    ? 'Sospendi account'
                    : 'Ripristina account'}
              </button>
            </div>
          </form>
        </Modal>
      )}
      {instanceDecision && (
        <Modal title={`Sbloccare ${instanceDecision}?`} onClose={() => setInstanceDecision(null)}>
          <p>Il server potrà essere contattato di nuovo per chiavi e consegne federate.</p>
          <form
            onSubmit={async (event) => {
              event.preventDefault();
              const form = new FormData(event.currentTarget);
              const ok = await act({
                type: 'moderate-instance',
                hostname: instanceDecision,
                blocked: false,
                reason: String(form.get('reason')),
              });
              if (ok) setInstanceDecision(null);
            }}
          >
            <label>
              Motivo della decisione
              <textarea name="reason" minLength={10} maxLength={500} rows={4} required autoFocus />
            </label>
            <div className="button-row">
              <button type="button" className="secondary" onClick={() => setInstanceDecision(null)}>
                Annulla
              </button>
              <button className="primary" disabled={busy}>
                {busy ? 'Salvataggio…' : 'Sblocca istanza'}
              </button>
            </div>
          </form>
        </Modal>
      )}
      {deleteOpen && (
        <Modal
          title={demo ? 'Cancella i dati della demo' : 'Elimina il tuo account'}
          onClose={() => setDeleteOpen(false)}
        >
          <p>
            {demo
              ? 'Verranno cancellate le modifiche fatte in questo browser e ripristinati i dati di esempio.'
              : 'Profilo, post e messaggi saranno eliminati. Questa operazione non si può annullare.'}
          </p>
          <form
            onSubmit={async (e) => {
              e.preventDefault();
              setBusy(true);
              try {
                if (demo) {
                  const demoStore = await import('@/lib/client/demo');
                  await demoStore.clearDemo();
                  const next = demoStore.seed();
                  setState(next);
                  setDeleteOpen(false);
                  navigate('home');
                  setNotice('Dati della demo ripristinati.');
                } else {
                  const f = new FormData(e.currentTarget);
                  await request('account/delete', {
                    password: f.get('password'),
                    confirmation: f.get('confirmation'),
                  });
                  await import('@/lib/client/chat-store').then((module) =>
                    module.clearUserChat(me.id),
                  );
                  setState(null);
                  setDeleteOpen(false);
                }
              } catch (e) {
                setNotice(
                  e instanceof Error
                    ? e.message
                    : demo
                      ? 'Dati della demo non cancellati. Ricarica la pagina e riprova.'
                      : 'Account non eliminato. Controlla la connessione e riprova.',
                );
              } finally {
                setBusy(false);
              }
            }}
          >
            {!demo && (
              <label>
                Password attuale
                <input name="password" type="password" autoComplete="current-password" required />
              </label>
            )}
            <label>
              Scrivi ELIMINA per confermare
              <input name="confirmation" pattern="ELIMINA" required autoComplete="off" />
            </label>
            <button className="danger" disabled={busy}>
              {busy ? 'Eliminazione…' : 'Elimina definitivamente'}
            </button>
          </form>
        </Modal>
      )}
    </div>
  );
  function followLabel(id: string) {
    const f = state!.follows.find((f) => f.follower_id === state!.me.id && f.following_id === id);
    return f ? (f.accepted ? 'Segui già' : 'Richiesto') : 'Segui';
  }
}
