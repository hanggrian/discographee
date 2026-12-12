# SPDX-License-Identifier: MIT

from asyncio import run
from threading import Lock
from time import monotonic, sleep

from aiohttp import ClientSession, ClientTimeout
from aiohttp_retry import ExponentialRetry, RetryClient

USER_AGENT = 'Discographee/0.1.0 ( https://github.com/hanggrian/discographee )'
API_URL = 'https://musicbrainz.org/ws/2'
RELEASE_INCLUDES = 'recordings+artist-credits+labels+release-groups+genres'
RECORDING_INCLUDES = 'artist-credits'
MIN_REQUEST_INTERVAL = 1.0

_rate_lock = Lock()
_last_request_time = 0.0


def build_release_query(artist, album):
    """Build a MusicBrainz Lucene query for an album and its artist."""
    return f'release:"{_escape(album)}" AND artist:"{_escape(artist)}"'


def _escape(term):
    return term.replace('"', '\\"')


def parse_release_search(payload):
    """Extract the release matches from a MusicBrainz search response."""
    matches = []
    for release in payload.get('releases', []):
        mbid = release.get('id')
        if not mbid:
            continue
        matches.append({
            'id': mbid,
            'title': release.get('title', ''),
            'score': release.get('score', 0),
        })
    return matches


def parse_release(payload):
    """Reduce a MusicBrainz release lookup response to the fields we use."""
    if not payload.get('id'):
        return None
    return {
        'id': payload['id'],
        'title': payload.get('title', ''),
        'date': payload.get('date', ''),
        'country': payload.get('country', ''),
        'status': payload.get('status', ''),
        'artists': [
            credit.get('name', '') for credit in payload.get('artist-credit', [])
        ],
        'labels': [
            (
                info.get('label', {}).get('name', ''),
                info.get('catalog-number', ''),
            )
            for info in payload.get('label-info', [])
        ],
        'release_group': payload.get('release-group', {}).get('title', ''),
        'genres': [
            genre.get('name', '')
            for genre in payload.get('release-group', {}).get('genres', [])
        ],
        'track_total': sum(
            len(media.get('tracks', [])) for media in payload.get('media', [])
        ),
        'tracks': [
            {
                'disc': media.get('position', 1),
                'number': track.get('number', ''),
                'title': track.get('title', ''),
                'length': track.get('length'),
                'recording_id': track.get('recording', {}).get('id', ''),
                'artists': [
                    credit.get('name', '')
                    for credit in track.get('artist-credit', [])
                ],
            }
            for media in payload.get('media', [])
            for track in media.get('tracks', [])
        ],
    }


def parse_recording(payload):
    """Reduce a MusicBrainz recording lookup response to the fields we use."""
    if not payload.get('id'):
        return None
    return {
        'id': payload['id'],
        'title': payload.get('title', ''),
        'length': payload.get('length'),
        'artists': [
            credit.get('name', '') for credit in payload.get('artist-credit', [])
        ],
    }


async def search_releases(artist, album):
    """Search MusicBrainz for releases matching the given album and artist."""
    params = {
        'query': build_release_query(artist, album),
        'fmt': 'json',
        'limit': '10',
    }

    async with ClientSession(
        headers={'User-Agent': USER_AGENT},
        timeout=ClientTimeout(total=15),
    ) as session:
        client = \
            RetryClient(
                session,
                retry_options=ExponentialRetry(attempts=3, statuses={429, 503}),
            )
        async with client.get(f'{API_URL}/release', params=params) as response:
            response.raise_for_status()
            payload = await response.json()

    return parse_release_search(payload)


async def lookup(entity, mbid):
    """Look up a MusicBrainz entity by its ID."""
    url = f'{API_URL}/{entity}/{mbid}'
    params = {'fmt': 'json'}
    if entity == 'release':
        params['inc'] = RELEASE_INCLUDES
    elif entity == 'recording':
        params['inc'] = RECORDING_INCLUDES

    async with ClientSession(
        headers={'User-Agent': USER_AGENT},
        timeout=ClientTimeout(total=15),
    ) as session:
        async with RetryClient(
            session,
            retry_options=ExponentialRetry(attempts=3, statuses={429, 503}),
        ).get(url, params=params) as response:
            response.raise_for_status()
            payload = await response.json()

    if entity == 'release':
        return parse_release(payload)
    if entity == 'recording':
        return parse_recording(payload)
    return None


def run_release_search(artist, album):
    """Run a release search from a worker thread, respecting the rate limit."""
    return _run_rate_limited(search_releases(artist, album))


def run_lookup(entity, mbid):
    """Run a lookup from a worker thread, respecting the rate limit."""
    return _run_rate_limited(lookup(entity, mbid))


def _run_rate_limited(coroutine):
    with _rate_lock:
        global _last_request_time
        wait = MIN_REQUEST_INTERVAL - (monotonic() - _last_request_time)
        if wait > 0:
            sleep(wait)
        try:
            return run(coroutine)
        finally:
            _last_request_time = monotonic()
